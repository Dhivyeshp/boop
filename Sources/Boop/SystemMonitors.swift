import AudioToolbox
import BoopCore
import CoreAudio
import Foundation
import IOKit.ps

struct BatteryState: Equatable {
    var percent: Int
    var isPluggedIn: Bool
}

@MainActor
final class BatteryMonitor {
    var onChange: ((BatteryState) -> Void)?

    func start() {
        report()
        // The monitor lives as long as the app, so an unretained pointer is safe.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in monitor.report() }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    private func report() {
        if let state = Self.read() { onChange?(state) }
    }

    /// Nil on Macs without a battery.
    private static func read() -> BatteryState? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let level = details[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = details[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            return BatteryState(percent: level * 100 / maximum,
                                isPluggedIn: details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}

/// Reports volume and mute changes of whichever output device is in use.
@MainActor
final class VolumeMonitor {
    var onChange: ((Double, Bool) -> Void)?
    var onHeadphones: ((String) -> Void)?

    private static let volume = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private static let mute = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private static let defaultOutput = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    private static let name = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private static let transport = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyTransportType,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    private var device = AudioObjectID(kAudioObjectUnknown)
    private var listener: AudioObjectPropertyListenerBlock?
    private var last: (level: Double, muted: Bool)?

    func start() {
        var address = Self.defaultOutput
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { [weak self] _, _ in
            Task { @MainActor in self?.outputChanged() }
        }
        attach()
    }

    private func outputChanged() {
        let previous = device
        attach()
        if device != previous, let name = wirelessName() { onHeadphones?(name) }
    }

    private func wirelessName() -> String? {
        let transport = Self.read(device, Self.transport, as: UInt32(0))
        guard transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE,
              let name = Self.read(device, Self.name, as: Unmanaged<CFString>?.none) else { return nil }
        return name?.takeRetainedValue() as String?
    }

    private func attach() {
        var volume = Self.volume, mute = Self.mute
        if let listener {
            AudioObjectRemovePropertyListenerBlock(device, &volume, .main, listener)
            AudioObjectRemovePropertyListenerBlock(device, &mute, .main, listener)
        }
        device = Self.read(AudioObjectID(kAudioObjectSystemObject), Self.defaultOutput,
                           as: AudioObjectID(kAudioObjectUnknown)) ?? AudioObjectID(kAudioObjectUnknown)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in self?.report() }
        }
        listener = block
        AudioObjectAddPropertyListenerBlock(device, &volume, .main, block)
        AudioObjectAddPropertyListenerBlock(device, &mute, .main, block)
        last = current() // switching devices isn't a volume change
    }

    private func current() -> (level: Double, muted: Bool)? {
        guard let level = Self.read(device, Self.volume, as: Float32(0)) else { return nil }
        return (Double(level), Self.read(device, Self.mute, as: UInt32(0)) == 1)
    }

    /// Both return false if this output has no such control, as with many HDMI displays.
    func step(up: Bool, fine: Bool) -> Bool {
        guard let now = current(),
              write(Self.volume, Float32(LevelStep.next(from: now.level, up: up, fine: fine))) else { return false }
        if now.muted { _ = write(Self.mute, UInt32(0)) }
        show()
        return true
    }

    func toggleMute() -> Bool {
        guard let now = current(), write(Self.mute, UInt32(now.muted ? 0 : 1)) else { return false }
        show()
        return true
    }

    /// Shows the level even if it didn't move, so a key press at full volume isn't ignored.
    private func show() {
        guard let now = current() else { return }
        last = now
        onChange?(now.level, now.muted)
    }

    private func report() {
        guard let now = current() else { return }
        if let last, last == now { return } // one key press can notify more than once
        last = now
        onChange?(now.level, now.muted)
    }

    private static func read<T>(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress, as initial: T) -> T? {
        var address = property, value = initial, size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0)
        }
        return status == noErr ? value : nil
    }

    private func write<T>(_ property: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var address = property
        var settable = DarwinBoolean(false)
        guard AudioObjectHasProperty(device, &address),
              AudioObjectIsPropertySettable(device, &address, &settable) == noErr, settable.boolValue else { return false }
        return withUnsafePointer(to: value) {
            AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<T>.size), $0)
        } == noErr
    }
}
