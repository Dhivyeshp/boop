import AppKit
import BoopCore
@preconcurrency import EventKit

/// Reads today's events and tasks. Nothing is stored or sent.
@MainActor
final class CalendarMonitor: ObservableObject {
    struct Source: Identifiable, Equatable {
        let id: String
        let title: String
        let color: NSColor
    }

    @Published private(set) var agenda = Agenda()
    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var sources: [Source] = []
    @Published private(set) var readsEvents = false
    @Published private(set) var readsTasks = false

    /// The next event, in the coming 12 hours.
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
        readsEvents = granted
        if granted { watch() }
        return granted
    }

    /// The same for the Reminders app.
    func startTasks() async -> Bool {
        let granted: Bool
        if #available(macOS 14, *) {
            granted = (try? await store.requestFullAccessToReminders()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .reminder)) ?? false
        }
        readsTasks = granted
        if granted { watch() }
        return granted
    }

    private func watch() {
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        }
        refresh()
    }

    func stop() {
        readsEvents = false
        agenda = Agenda()
        sources = []
        onChange?(nil)
        stopIfUnused()
    }

    func stopTasks() {
        readsTasks = false
        tasks = []
        stopIfUnused()
    }

    private func stopIfUnused() {
        guard !readsEvents, !readsTasks, let observer else { return }
        NotificationCenter.default.removeObserver(observer)
        self.observer = nil
    }

    func refresh() {
        guard observer != nil else { return }
        if readsEvents { refreshEvents() }
        if readsTasks { refreshTasks() }
    }

    private func refreshEvents() {
        let store = store, hidden = Set(Settings.hiddenCalendars)
        // Reading can take a while with many calendars, and this runs just as the notch opens.
        DispatchQueue.global(qos: .userInitiated).async {
            let all = store.calendars(for: .event)
            let sources = all.map { Source(id: $0.calendarIdentifier, title: $0.title, color: $0.color) }
                .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            let shown = all.filter { !hidden.contains($0.calendarIdentifier) }
            let now = Date(), today = Calendar.current.startOfDay(for: now)
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? now
            let agenda = Agenda(Self.events(in: store, from: today, to: tomorrow, of: shown))
            let next = UpcomingEvent.next(in: Self.events(in: store, from: now, to: now.addingTimeInterval(12 * 3600), of: shown), now: now)
            Task { @MainActor [weak self] in
                guard let self, self.readsEvents else { return }
                if self.sources != sources { self.sources = sources }
                if self.agenda != agenda { self.agenda = agenda }
                self.onChange?(next)
            }
        }
    }

    private nonisolated static func events(in store: EKEventStore, from start: Date, to end: Date, of calendars: [EKCalendar]) -> [UpcomingEvent] {
        // No calendars at all would mean every one of them.
        guard !calendars.isEmpty else { return [] }
        return store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: calendars))
            .filter { $0.status != .canceled }.map {
                UpcomingEvent(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate, isAllDay: $0.isAllDay,
                              call: MeetingLink.find(in: [$0.url?.absoluteString, $0.location, $0.notes]))
            }
    }

    // MARK: Tasks

    private func refreshTasks() {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))
        let due = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: tomorrow, calendars: nil)
        store.fetchReminders(matching: due) { found in
            let items = TaskItem.sorted((found ?? []).map {
                TaskItem(id: $0.calendarItemIdentifier, title: $0.title ?? "Reminder", due: $0.dueDateComponents.flatMap(Calendar.current.date(from:)))
            })
            Task { @MainActor [weak self] in
                guard let self, self.readsTasks, self.tasks != items else { return }
                self.tasks = items
            }
        }
    }

    /// Ticks it off in Reminders. It stays for a moment, crossed out, so a slip can be undone.
    func toggle(_ task: TaskItem) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }),
              let reminder = store.calendarItem(withIdentifier: task.id) as? EKReminder else { return }
        reminder.isCompleted = !task.isDone
        do { try store.save(reminder, commit: true) } catch { return }
        tasks[index].isDone.toggle()
    }

    #if DEBUG
    func setSample(_ events: [UpcomingEvent], tasks: [TaskItem]) {
        (readsEvents, readsTasks) = (true, true)
        agenda = Agenda(events)
        self.tasks = tasks
    }
    #endif
}

extension Settings {
    @Stored("hiddenCalendars") static var hiddenCalendars: [String] = []
    @Stored("showsTasks") static var showsTasks = false
}
