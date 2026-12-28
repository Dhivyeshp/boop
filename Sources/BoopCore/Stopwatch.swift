import Foundation

/// Counts up. Like the countdown, it stores when it started rather than counting ticks.
public struct Stopwatch: Equatable, Sendable {
    public private(set) var laps: [TimeInterval] = []
    private var startedAt: Date?
    private var banked: TimeInterval = 0

    public init() {}

    public var isRunning: Bool { startedAt != nil }
    public var isFresh: Bool { startedAt == nil && banked == 0 }

    public func elapsed(at now: Date) -> TimeInterval {
        banked + (startedAt.map { max(now.timeIntervalSince($0), 0) } ?? 0)
    }

    public mutating func toggle(now: Date) {
        if startedAt != nil {
            banked = elapsed(at: now)
            startedAt = nil
        } else {
            startedAt = now
        }
    }

    /// Notes the time since the last lap.
    public mutating func lap(now: Date) {
        guard isRunning else { return }
        laps.append(elapsed(at: now) - laps.reduce(0, +))
    }

    public mutating func reset() { self = Stopwatch() }

    /// "1:05.3": tenths, because hundredths only flicker.
    public static func label(_ seconds: TimeInterval) -> String {
        let tenths = Int((max(seconds, 0) * 10 + 0.0001).rounded(.down))
        return NowPlaying.clock(Double(tenths / 10)) + ".\(tenths % 10)"
    }
}
