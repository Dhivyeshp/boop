import Foundation

/// How much Boop may move, so that it doesn't cost battery anyone would notice.
public enum PowerBudget: Equatable, Sendable {
    case pluggedIn, battery
    /// Low Power Mode: it still answers, but does nothing on its own.
    case saver
    /// The screen is off, so there is nobody to move for.
    case screenOff

    public init(isPluggedIn: Bool, isLowPower: Bool, isScreenOn: Bool) {
        self = !isScreenOn ? .screenOff : isLowPower ? .saver : isPluggedIn ? .pluggedIn : .battery
    }

    /// Frames a second while Boop springs, looks or blinks. The screen may allow fewer.
    public var lively: Int { self == .pluggedIn ? 120 : self == .screenOff ? 0 : 60 }
    /// While it only breathes and types.
    public var idle: Int { self == .pluggedIn ? 30 : self == .battery ? 24 : 0 }
    /// For the tiny dance beside the camera, which can go on for hours.
    public var small: Int { self == .pluggedIn ? 24 : self == .battery ? 12 : 0 }
    /// Seconds between two little things Boop does on its own, such as a blink.
    public var fidgetPause: ClosedRange<Double> { self == .pluggedIn ? 1.4...3.4 : 2.4...5 }
    /// Seconds between looks at the clipboard.
    public var clipboardInterval: Double { self == .pluggedIn ? 0.6 : self == .battery ? 1 : 2 }
}
