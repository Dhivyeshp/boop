import Foundation

/// What the closed notch shows beside the camera.
public enum Activity: Equatable, Sendable {
    case none
    /// Boop itself, when nothing else is going on.
    case face
    case music
    case timer
    case timerDone
    case charging(percent: Int)
    case lowBattery(percent: Int)
    case volume(level: Double, muted: Bool)
    case brightness(level: Double)
    case headphones(name: String)

    /// Space needed on each side of the notch.
    public var wingWidth: CGFloat {
        switch self {
        case .none: return 0
        case .music, .face: return 38
        case .charging, .lowBattery, .timer, .timerDone: return 58
        case .volume, .brightness: return 84
        case .headphones: return 110
        }
    }
}

public enum BatteryWarning {
    /// True when the level has just dropped to 20% or 10%, so each is announced once.
    public static func isDue(from old: Int, to new: Int) -> Bool {
        [20, 10].contains { old > $0 && new <= $0 }
    }
}

/// Decides which activity wins: a short-lived one (volume, charging) covers
/// the ongoing one (a timer, then music) until it expires.
public struct ActivityArbiter: Sendable {
    public var isMusicPlaying = false
    public var hasTimer = false
    public var hasFace = false
    private var transient: Activity?
    private var expires = Date.distantPast

    public init() {}

    public mutating func show(_ activity: Activity, for seconds: TimeInterval, now: Date) {
        transient = activity
        expires = now.addingTimeInterval(seconds)
    }

    public func current(at now: Date) -> Activity {
        if let transient, now < expires { return transient }
        if hasTimer { return .timer }
        if isMusicPlaying { return .music }
        return hasFace ? .face : .none
    }
}
