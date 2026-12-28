import Foundation

/// The events of one day.
public struct Agenda: Equatable, Sendable {
    public let allDay: [UpcomingEvent]
    public let timed: [UpcomingEvent]

    public init(_ events: [UpcomingEvent] = []) {
        allDay = events.filter(\.isAllDay)
        timed = events.filter { !$0.isAllDay }.sorted { ($0.start, $0.end) < ($1.start, $1.end) }
    }

    public var isEmpty: Bool { allDay.isEmpty && timed.isEmpty }

    /// What is on now or still to come.
    public func left(at now: Date) -> [UpcomingEvent] { timed.filter { $0.end > now } }

    public func summary(at now: Date) -> String {
        let left = left(at: now)
        if left.isEmpty { return timed.isEmpty ? "Nothing planned" : "Done for the day" }
        return left.count == 1 ? "1 event left" : "\(left.count) events left"
    }
}

/// A task from the Reminders app.
public struct TaskItem: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var due: Date?
    public var isDone: Bool

    public init(id: String, title: String, due: Date?, isDone: Bool = false) {
        (self.id, self.title, self.due, self.isDone) = (id, title, due, isDone)
    }

    /// The oldest first, and those without a date at the end.
    public static func sorted(_ items: [TaskItem]) -> [TaskItem] {
        items.sorted { ($0.due ?? .distantFuture, $0.title) < ($1.due ?? .distantFuture, $1.title) }
    }
}
