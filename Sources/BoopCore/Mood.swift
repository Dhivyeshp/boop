#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// How Boop feels. The face and the words follow from this.
public enum Mood: String, CaseIterable, Sendable {
    case awake, happy, tired, yawning, asleep, grooving, proud, booped, tickled, excited

    public var line: String {
        switch self {
        case .awake: return "Hi, I'm Boop"
        case .happy: return "Mmm, electricity"
        case .tired: return "Could use a charger"
        case .yawning: return "Getting sleepy"
        case .asleep: return "Zzz"
        case .grooving: return "This one's good"
        case .proud: return "Time's up, nice work"
        case .booped: return "Boop!"
        case .tickled: return "Hahaha, stop it!"
        case .excited: return "Ooh, for me?"
        }
    }
}

/// Everything that shapes the mood, strongest first in `mood(at:)`.
public struct Feelings: Sendable {
    public static let sleepsAfter: TimeInterval = 180

    public var isMusicPlaying = false
    public var isCharging = false
    public var batteryPercent: Int?
    private var lastStir: Date
    private var boopedUntil = Date.distantPast
    private var proudUntil = Date.distantPast
    private var tickledUntil = Date.distantPast
    private var recentBoops: [Date] = []
    private var perkedUntil = Date.distantPast
    /// A file is being dragged nearby.
    public var isOffered = false

    /// This many boops within `ticklesWithin` seconds tickle.
    public static let ticklesAt = 6
    static let ticklesWithin: TimeInterval = 4

    public init(now: Date) { lastStir = now }

    /// The pointer moved or something happened, so Boop stays up or wakes up.
    public mutating func stir(now: Date) { lastStir = now }

    public mutating func boop(now: Date) {
        lastStir = now
        boopedUntil = now.addingTimeInterval(0.7)
        recentBoops = recentBoops.filter { now.timeIntervalSince($0) < Self.ticklesWithin } + [now]
        if recentBoops.count >= Self.ticklesAt {
            recentBoops = []
            tickledUntil = now.addingTimeInterval(2.5)
        }
    }

    public mutating func finishTimer(now: Date) {
        lastStir = now
        proudUntil = now.addingTimeInterval(6)
    }

    /// There is something to look at.
    public mutating func perkUp(now: Date, for seconds: TimeInterval) {
        lastStir = now
        perkedUntil = now.addingTimeInterval(seconds)
    }

    public func mood(at now: Date) -> Mood {
        if now < tickledUntil { return .tickled }
        if now < boopedUntil { return .booped }
        if isOffered || now < perkedUntil { return .excited }
        if now < proudUntil { return .proud }
        if isMusicPlaying { return .grooving }
        if now.timeIntervalSince(lastStir) >= Self.sleepsAfter { return .asleep }
        if isCharging { return .happy }
        if let batteryPercent, batteryPercent <= 20 { return .tired }
        return .awake
    }
}

/// Little things Boop does when nothing is going on.
public enum Fidget: CaseIterable, Sendable {
    case blink, blinkTwice, wink, glanceLeft, glanceRight, lookAround, bob, hop, tilt

    /// Blinks most of all, and something else about every other time. `roll` is from 0 up to 1.
    public static func pick(_ roll: Double) -> Fidget {
        switch roll {
        case ..<0.34: return .blink
        case ..<0.48: return .blinkTwice
        case ..<0.53: return .wink
        case ..<0.61: return .glanceLeft
        case ..<0.69: return .glanceRight
        case ..<0.79: return .lookAround
        case ..<0.87: return .bob
        case ..<0.93: return .hop
        default: return .tilt
        }
    }
}

public enum Gaze {
    /// Where the eyes point, from -1 to 1 each way with y upward. Far away things are ignored.
    /// The result moves in quarter steps, so tiny pointer movements don't redraw anything.
    public static func toward(_ target: CGPoint, from eyes: CGPoint, reach: CGFloat = 700) -> CGPoint {
        let dx = target.x - eyes.x, dy = target.y - eyes.y
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance <= reach else { return .zero }
        // Eyes are turned all the way at 150 points.
        let scale = 1 / max(distance, 150)
        func step(_ value: CGFloat) -> CGFloat { (value * scale * 4).rounded() / 4 }
        return CGPoint(x: step(dx), y: step(dy))
    }
}
