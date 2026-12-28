import Foundation

public struct UpcomingEvent: Equatable, Sendable {
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    /// The video call, if it has one.
    public var call: URL?

    public init(title: String, start: Date, end: Date, isAllDay: Bool, call: URL? = nil) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.call = call
    }

    /// The next one to start, or the one that is on if nothing else is coming.
    public static func next(in events: [UpcomingEvent], now: Date) -> UpcomingEvent? {
        let timed = events.filter { !$0.isAllDay && $0.end > now }.sorted { $0.start < $1.start }
        return timed.first { $0.start > now } ?? timed.last
    }

    /// Whether it is time to join: from a little before the start until the end.
    public func isJoinable(at now: Date) -> Bool { call != nil && now >= start.addingTimeInterval(-600) && now < end }

    /// "Now" or "in 12 min"; nil when it is an hour or more away and the clock time says it better.
    public func countdown(at now: Date) -> String? {
        if start <= now { return "Now" }
        let minutes = Int((start.timeIntervalSince(now) / 60).rounded(.up))
        return minutes < 60 ? "in \(minutes) min" : nil
    }
}
