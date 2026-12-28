import Foundation

/// A timer that can be paused. It stores when it ends rather than counting ticks, so it never drifts.
public struct Countdown: Equatable, Sendable {
    public private(set) var duration: TimeInterval
    private var endsAt: Date
    private var pausedRemaining: TimeInterval?

    public init(duration: TimeInterval, now: Date) {
        self.duration = duration
        endsAt = now.addingTimeInterval(duration)
    }

    public var isPaused: Bool { pausedRemaining != nil }

    public func remaining(at now: Date) -> TimeInterval {
        max(pausedRemaining ?? endsAt.timeIntervalSince(now), 0)
    }

    /// 1 at the start, 0 at the end.
    public func fraction(at now: Date) -> Double {
        duration > 0 ? min(remaining(at: now) / duration, 1) : 0
    }

    /// Rounded up, so it starts at the full time and shows 0:00 only when it is over.
    public func label(at now: Date) -> String {
        NowPlaying.clock((remaining(at: now) - 0.001).rounded(.up))
    }

    public mutating func toggle(now: Date) {
        if let left = pausedRemaining {
            endsAt = now.addingTimeInterval(left)
            pausedRemaining = nil
        } else {
            pausedRemaining = remaining(at: now)
        }
    }

    public mutating func add(_ seconds: TimeInterval) {
        duration += seconds
        endsAt.addTimeInterval(seconds)
        if let left = pausedRemaining { pausedRemaining = left + seconds }
    }
}
