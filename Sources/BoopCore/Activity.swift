import Foundation

/// What the closed notch shows beside the camera.
public enum Activity: Equatable, Sendable {
    case none
    /// Boop itself, when nothing else is going on.
    case face
    case music
    case timer
    case timerDone
    /// An event is about to start, or just did.
    case event
    /// `detail` is how fast and how long, when that is known.
    case charging(percent: Int, detail: String? = nil)
    case lowBattery(percent: Int)
    case volume(level: Double, muted: Bool)
    case brightness(level: Double)
    case headphones(name: String)
    /// The title of a song that just started.
    case songTitle(String)
    /// A file on its way to the Downloads folder, with how much has arrived.
    case download(name: String, size: String)
    /// A command that is running.
    case task(name: String, start: Date)
    /// Any short message with a symbol: gone offline, time for a break, something from a script.
    case notice(symbol: String, text: String)
    /// Boop itself has something to say.
    case says(String)

    /// Space needed on each side of the notch.
    public var wingWidth: CGFloat {
        switch self {
        case .none: return 0
        case .music, .face: return 38
        case let .charging(_, detail): return detail == nil ? 58 : 140
        case .lowBattery, .timer, .timerDone, .event, .task: return 58
        case .volume, .brightness: return 84
        case .headphones: return 110
        case let .songTitle(text), let .notice(_, text), let .says(text): return Self.width(for: text)
        case .download: return 96
        }
    }

    var isImportant: Bool {
        switch self {
        case .timerDone, .event, .lowBattery, .volume, .brightness: return true
        default: return false
        }
    }

    /// Both sides are equally wide, so long texts are cut off rather than reaching far into the menu bar.
    static func width(for text: String) -> CGFloat { min(max(CGFloat(text.count) * 6.6 + 22, 58), 170) }
}

public enum ChargeDetail {
    /// "96 W, 1 h 5 min"; nil if neither is known.
    public static func text(watts: Int?, minutes: Int?) -> String? {
        let power = watts.flatMap { $0 > 0 ? "\($0) W" : nil }
        let time = minutes.flatMap { minutes -> String? in
            guard minutes > 0, minutes < 1_440 else { return nil }
            return minutes < 60 ? "\(minutes) min" : minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
        }
        let parts = [power, time].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

public enum BatteryWarning {
    /// True when the level has just dropped to 20% or 10%, so each is announced once.
    public static func isDue(from old: Int, to new: Int) -> Bool {
        [20, 10].contains { old > $0 && new <= $0 }
    }
}

/// When an event is close enough to mention.
public enum HeadsUp {
    static let before: TimeInterval = 600
    static let after: TimeInterval = 60

    public static func isDue(for start: Date, at now: Date) -> Bool {
        now >= start.addingTimeInterval(-before) && now < start.addingTimeInterval(after)
    }

    /// When `isDue` changes next; nil once it is over.
    public static func nextChange(for start: Date, at now: Date) -> Date? {
        [start.addingTimeInterval(-before), start.addingTimeInterval(after)].first { $0 > now }
    }
}

/// Decides which activity wins: a short-lived one (volume, charging) covers
/// the ongoing one (a timer, an event about to start, then music) until it expires.
public struct ActivityArbiter: Sendable {
    public var isMusicPlaying = false
    public var hasTimer = false
    public var hasFace = false
    /// Only what matters now: timers, events, low battery and the keys being pressed.
    public var isQuiet = false
    public var eventStart: Date?
    public var download: Activity?
    public var task: Activity?
    private var transient: Activity?
    private var expires = Date.distantPast

    public init() {}

    public mutating func show(_ activity: Activity, for seconds: TimeInterval, now: Date) {
        if isQuiet, !activity.isImportant { return }
        transient = activity
        expires = now.addingTimeInterval(seconds)
    }

    public func current(at now: Date) -> Activity {
        if let transient, now < expires { return transient }
        if hasTimer { return .timer }
        if let eventStart, HeadsUp.isDue(for: eventStart, at: now) { return .event }
        if isQuiet { return .none }
        if let task { return task }
        if let download { return download }
        if isMusicPlaying { return .music }
        return hasFace ? .face : .none
    }
}
