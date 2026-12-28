import AudioToolbox
import BoopCore
import CoreAudio
import Foundation
import IOKit.ps

struct BatteryState: Equatable {
    var percent: Int
    var isPluggedIn: Bool
    /// How fast it charges and how long until it is full, once macOS knows.
    var detail: String?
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
            let isPluggedIn = details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            let adapter = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
            let isCharging = details[kIOPSIsChargingKey] as? Bool == true
            return BatteryState(percent: level * 100 / maximum, isPluggedIn: isPluggedIn,
                                detail: isPluggedIn ? ChargeDetail.text(watts: adapter?[kIOPSPowerAdapterWattsKey] as? Int,
                                                                        minutes: isCharging ? details[kIOPSTimeToFullChargeKey] as? Int : nil) : nil)
        }
        return nil
    }
}

struct SoundOutput: Identifiable, Equatable {
    let id: AudioObjectID
    let name: String
    let symbol: String
}

/// Reports volume and mute changes of whichever output device is in use, and lets another one be chosen.
@MainActor
final class VolumeMonitor: ObservableObject {
    @Published private(set) var outputs: [SoundOutput] = []
    @Published private(set) var output: SoundOutput?
    /// Nil if this output has no volume of its own, as with many HDMI displays.
    @Published private(set) var level: Double?
    @Published private(set) var isMuted = false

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

    private static let devices = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private static let canBeDefault = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyDeviceCanBeDefaultDevice,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private static let isHidden = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyIsHidden,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    /// Picked by hand in the notch, so it is no news that it is now in use.
    private var picked: AudioObjectID?
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var listener: AudioObjectPropertyListenerBlock?
    private var last: (level: Double, muted: Bool)?

    func start() {
        var address = Self.defaultOutput
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { [weak self] _, _ in
            Task { @MainActor in self?.outputChanged() }
        }
        var devices = Self.devices
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &devices, .main) { [weak self] _, _ in
            Task { @MainActor in self?.listOutputs() }
        }
        attach()
    }

    private func outputChanged() {
        let previous = device
        attach()
        if device != previous, device != picked, let name = wirelessName() { onHeadphones?(name) }
        picked = nil
    }

    // MARK: Choosing an output

    private func listOutputs() {
        var address = Self.devices, size = UInt32(0)
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return }
        outputs = ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size).compactMap { id in
            guard Self.read(id, Self.canBeDefault, as: UInt32(0)) == 1, Self.read(id, Self.isHidden, as: UInt32(0)) != 1,
                  let name = Self.name(of: id) else { return nil }
            return SoundOutput(id: id, name: name, symbol: Self.symbol(of: id))
        }
        output = outputs.first { $0.id == device }
    }

    func choose(_ output: SoundOutput) {
        guard output.id != device else { return }
        picked = output.id
        var address = Self.defaultOutput, id = output.id
        let status = AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
                                                UInt32(MemoryLayout<AudioObjectID>.size), &id)
        if status != noErr { picked = nil }
    }

    private static func name(of id: AudioObjectID) -> String? {
        read(id, name, as: Unmanaged<CFString>?.none)??.takeRetainedValue() as String?
    }

    private static func symbol(of id: AudioObjectID) -> String {
        switch read(id, transport, as: UInt32(0)) {
        case kAudioDeviceTransportTypeBuiltIn: return "laptopcomputer"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: return "headphones"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: return "display"
        case kAudioDeviceTransportTypeAirPlay: return "airplayaudio"
        default: return "hifispeaker"
        }
    }

    // MARK: Volume

    /// From the slider in the notch, which shows the level itself.
    func set(level: Double) {
        guard write(Self.volume, Float32(level)) else { return }
        if level > 0, isMuted { _ = write(Self.mute, UInt32(0)) }
        last = current()
        publish()
    }

    private func publish() {
        let now = current()
        if level != now?.level { level = now?.level }
        if isMuted != (now?.muted ?? false) { isMuted = now?.muted ?? false }
    }

    #if DEBUG
    func setSample(_ names: [(String, String)], level: Double) {
        outputs = names.enumerated().map { SoundOutput(id: AudioObjectID($0.offset + 1), name: $0.element.0, symbol: $0.element.1) }
        output = outputs.first
        self.level = level
    }
    #endif

    private func wirelessName() -> String? {
        let transport = Self.read(device, Self.transport, as: UInt32(0))
        guard transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE,
              let name = Self.name(of: device) else { return nil }
        return name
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
        publish()
        listOutputs()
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
        publish()
        last = now
        onChange?(now.level, now.muted)
    }

    private func report() {
        publish()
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
