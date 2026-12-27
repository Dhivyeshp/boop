import BoopCore
import EventKit

/// Reads the next event in the coming 12 hours. Nothing is stored or sent.
@MainActor
final class CalendarMonitor {
    var onChange: ((UpcomingEvent?) -> Void)?

    private let store = EKEventStore()
    private var observer: NSObjectProtocol?

    /// Returns whether the calendar may be read.
    func start() async -> Bool {
        let granted: Bool
        if #available(macOS 14, *) {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .event)) ?? false
        }
        guard granted else { return false }
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        }
        refresh()
        return true
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        onChange?(nil)
    }

    func refresh() {
        guard observer != nil else { return }
        let now = Date()
        let range = store.predicateForEvents(withStart: now, end: now.addingTimeInterval(12 * 3600), calendars: nil)
        let events = store.events(matching: range).filter { $0.status != .canceled }.map {
            UpcomingEvent(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate, isAllDay: $0.isAllDay)
        }
        onChange?(UpcomingEvent.next(in: events, now: now))
    }
}
