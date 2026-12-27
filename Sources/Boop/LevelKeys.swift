import AppKit
import BoopCore

/// Catches the volume and brightness keys before macOS does, which is what keeps its pop-ups away.
/// Needs Accessibility. A key the handler can't act on is passed along to macOS.
@MainActor
final class LevelKeys {
    /// Returns whether the key was dealt with.
    var onKey: ((MediaKey, _ fine: Bool) -> Bool)?

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var waiting: Task<Void, Never>?
    private var held: Set<MediaKey> = []

    /// Starts now, or as soon as Accessibility is allowed.
    func start(askForPermission: Bool) {
        guard tap == nil else { return }
        waiting?.cancel()
        waiting = nil
        if AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": askForPermission] as CFDictionary), install() { return }
        waiting = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, !Task.isCancelled else { return }
                if AXIsProcessTrusted(), self.install() { return }
            }
        }
    }

    func stop() {
        waiting?.cancel()
        waiting = nil
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        held = []
    }

    private func install() -> Bool {
        // The owner keeps this object for the app's lifetime, so an unretained pointer is safe.
        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: 1 << NSEvent.EventType.systemDefined.rawValue,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let keys = Unmanaged<LevelKeys>.fromOpaque(context).takeUnretainedValue()
                // The tap is on the main run loop.
                let handled = MainActor.assumeIsolated { keys.handle(type, event) }
                return handled ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return false }
        self.tap = tap
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        return true
    }

    private func handle(_ type: CGEventType, _ cgEvent: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard type.rawValue == UInt32(NSEvent.EventType.systemDefined.rawValue),
              let event = NSEvent(cgEvent: cgEvent), event.subtype.rawValue == 8, // media keys
              let (key, isDown) = MediaKey.decode(event.data1) else { return false }
        guard isDown else { return held.remove(key) != nil }

        let option = event.modifierFlags.contains(.option), shift = event.modifierFlags.contains(.shift)
        if option && !shift { return false } // opens System Settings
        guard onKey?(key, option && shift) == true else { return false }
        held.insert(key)
        return true
    }
}

/// Brightness of the built-in display. macOS has no public call for it, so this
/// looks up the private one and does nothing if a macOS update removes it.
@MainActor
final class BrightnessControl {
    private typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let getter: Getter?
    private let setter: Setter?

    init() {
        let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
        getter = library.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: Getter.self) }
        setter = library.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: Setter.self) }
    }

    /// Returns the new level, or nil if there is no built-in display to change.
    func step(up: Bool, fine: Bool) -> Double? {
        guard let getter, let setter, let display = Self.builtInDisplay() else { return nil }
        var level: Float = 0
        guard getter(display, &level) == 0 else { return nil }
        let next = LevelStep.next(from: Double(level), up: up, fine: fine)
        return setter(display, Float(next)) == 0 ? next : nil
    }

    private static func builtInDisplay() -> CGDirectDisplayID? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(16, &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}
