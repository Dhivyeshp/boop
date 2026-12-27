import AudioToolbox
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

    private static let volume = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private static let mute = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private static let defaultOutput = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    private var device = AudioObjectID(kAudioObjectUnknown)
    private var listener: AudioObjectPropertyListenerBlock?
    private var last: (level: Double, muted: Bool)?

    func start() {
        var address = Self.defaultOutput
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { [weak self] _, _ in
            Task { @MainActor in self?.attach() }
        }
        attach()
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

    private func report() {
        guard let now = current() else { return }
        if let last, last == now { return } // one key press can notify more than once
        last = now
        onChange?(now.level, now.muted)
    }

    private static func read<T>(_ object: AudioObjectID, _ property: AudioObjectPropertyAddress, as initial: T) -> T? {
        var address = property, value = initial, size = UInt32(MemoryLayout<T>.size)
        let status = AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }
}
