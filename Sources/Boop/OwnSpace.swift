import AppKit

/// A space of its own for the notch, above the desktops and full-screen apps, so it stays put while they slide by.
/// A window that joins all spaces still goes away for the length of the slide to a full-screen app.
/// macOS has no public way to do this, so the calls are looked up by name, and without them the notch works as it did before.
@MainActor
enum OwnSpace {
    private typealias Connect = @convention(c) () -> Int32
    private typealias Active = @convention(c) (Int32) -> UInt64
    private typealias Create = @convention(c) (Int32, Int32, CFDictionary?) -> UInt64
    private typealias SetLevel = @convention(c) (Int32, UInt64, Int32) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Int32
    private typealias Add = @convention(c) (Int32, CFArray, CFArray) -> Int32

    /// Above every desktop, which are at 0, and well below the lock screen, where nobody should get at the notch.
    private static let level: Int32 = 100

    private static let system = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

    private static func find<Call>(_ name: String, as type: Call.Type) -> Call? {
        dlsym(system, name).map { unsafeBitCast($0, to: type) }
    }

    private static let space: (connection: Int32, id: UInt64)? = {
        guard let connect = find("SLSMainConnectionID", as: Connect.self), let create = find("SLSSpaceCreate", as: Create.self),
              let setLevel = find("SLSSpaceSetAbsoluteLevel", as: SetLevel.self), let show = find("SLSShowSpaces", as: Show.self) else { return nil }
        let connection = connect(), id = create(connection, 1, nil)
        guard id != 0 else { return nil }
        _ = setLevel(connection, id, level)
        _ = show(connection, [id] as CFArray)
        return (connection, id)
    }()

    /// Back among the desktops. A window in a space of its own gets clicks, but nothing can be dropped on it.
    static func release(_ window: NSWindow) {
        guard window.windowNumber > 0, let space, let active = find("SLSGetActiveSpace", as: Active.self),
              let add = find("SLSAddWindowsToSpaces", as: Add.self), let remove = find("SLSRemoveWindowsFromSpaces", as: Add.self) else { return }
        let windows = [window.windowNumber] as CFArray
        _ = add(space.connection, windows, [active(space.connection)] as CFArray)
        _ = remove(space.connection, windows, [space.id] as CFArray)
    }

    /// Only once the window is on screen, because it has no number before that.
    static func hold(_ window: NSWindow) {
        guard Settings.usesOwnSpace, window.windowNumber > 0, let space, let add = find("SLSAddWindowsToSpaces", as: Add.self) else { return }
        _ = add(space.connection, [window.windowNumber] as CFArray, [space.id] as CFArray)
    }
}

extension Settings {
    /// Not in the settings window. It is a way out, should a new macOS not get along with it.
    @Stored("usesOwnSpace") static var usesOwnSpace = true
}
