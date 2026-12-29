import AppKit
import BoopCore

/// The timers, the focus session, the stopwatch and the clocks.
@MainActor
final class TimeModel: ObservableObject {
    enum Mode: String, CaseIterable, Storable {
        case timer, focus, stopwatch, clocks

        var title: String { self == .timer ? "Timer" : self == .focus ? "Focus" : self == .stopwatch ? "Stopwatch" : "Clocks" }
        var symbol: String { self == .timer ? "timer" : self == .focus ? "target" : self == .stopwatch ? "stopwatch" : "globe" }
    }

    @Published var mode = Settings.timeMode { didSet { Settings.timeMode = mode } }
    @Published private(set) var shelf = TimerShelf()
    @Published private(set) var watch = Stopwatch()
    @Published private(set) var focus: FocusSession?
    @Published private(set) var presets = TimerPresets(Settings.timerPresets) { didSet { Settings.timerPresets = presets.minutes } }
    /// The length on the dial. The last one used comes back.
    @Published var length = Settings.timerLength { didSet { Settings.timerLength = length } }
    @Published private(set) var clocks = Settings.clocks.compactMap(WorldClock.init) { didSet { Settings.clocks = clocks.map(\.id) } }

    /// Rounds of focus finished so far.
    @Published private(set) var log = Settings.focusLog { didSet { Settings.focusLog = log } }

    var onChange: (() -> Void)?
    /// Called with something new to wear.
    var onEarn: ((Outfit.Extra) -> Void)?
    /// Called with what to say when a timer is over, and again while nobody has noticed.
    var onRing: ((_ message: String, _ isReminder: Bool) -> Void)?

    private var focusTimer: UUID?
    private var waiting: Task<Void, Never>?
    private var nagging: Task<Void, Never>?

    var focusCountdown: Countdown? { shelf.items.first { $0.id == focusTimer }?.countdown }

    /// The timers without the one that belongs to the focus session.
    var timers: [TimerShelf.Item] { shelf.items.filter { $0.id != focusTimer } }

    /// Something is being timed, or waits to be continued.
    var isBusy: Bool { !shelf.items.isEmpty || focus != nil || watch.isRunning || watch.elapsed(at: Date()) > 0 }

    // MARK: Timers

    func start(minutes: Int) {
        length = minutes
        change { $0.add(Countdown(duration: Double(minutes) * 60, now: Date()), now: Date()) }
    }

    func toggle(_ id: UUID) { change { $0.change(id, now: Date()) { $0.toggle(now: Date()) } } }
    func addMinute(_ id: UUID) { change { $0.change(id, now: Date()) { $0.add(60) } } }
    func stop(_ id: UUID) {
        if id == focusTimer { endFocus() } else { change { $0.remove(id) } }
    }

    func stepLength(up: Bool) { length = TimerPresets.step(length, up: up) }

    /// Saves the length on the dial as a preset, or forgets it.
    func togglePreset() {
        var next = presets
        if next.contains(length) { next.remove(length) } else { _ = next.add(length) }
        presets = next
    }

    private func change(_ body: (inout TimerShelf) -> Void) {
        body(&shelf)
        noticed()
        schedule()
    }

    private func schedule() {
        onChange?()
        waiting?.cancel()
        guard shelf.nextRing(at: Date()) != nil else { return }
        waiting = Task { [weak self] in
            // Short naps, so it is right again soon after the Mac has slept.
            while !Task.isCancelled, let left = self?.shelf.nextRing(at: Date()), left > 0 {
                try? await Task.sleep(nanoseconds: UInt64(min(left, 5) * 1_000_000_000))
            }
            guard let self, !Task.isCancelled else { return }
            self.ring()
        }
    }

    private func ring() {
        let isFocus = focusCountdown.map { !$0.isPaused && $0.remaining(at: Date()) <= 0 } ?? false
        guard shelf.removeFinished(at: Date()) > 0 else { return }
        var message = "Done"
        if isFocus, var session = focus {
            focusTimer = nil
            // Only rounds that ran to the end count, not skipped ones.
            if session.phase == .work { log.finishRound(at: Date()).forEach { onEarn?($0) } }
            if session.advance() {
                focus = session
                message = session.phase == .work ? "Focus" : "Break"
                focusTimer = shelf.add(Countdown(duration: Double(session.minutes) * 60, now: Date()), now: Date())
            } else {
                focus = nil
            }
        }
        schedule()
        onRing?(message, false)
        // A session goes on by itself, so only plain timers need someone to notice.
        if !isFocus { nag(message) }
    }

    private func nag(_ message: String) {
        nagging?.cancel()
        nagging = Task { [weak self] in
            for _ in 0..<3 {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                guard let self, !Task.isCancelled, Settings.repeatsRing else { return }
                self.onRing?(message, true)
            }
        }
    }

    /// Someone has looked, so there is no need to say it again.
    func noticed() {
        nagging?.cancel()
        nagging = nil
    }

    // MARK: Focus

    func startFocus() {
        guard focus == nil, !shelf.isFull else { return }
        let session = FocusSession(plan: Settings.focusPlan)
        focus = session
        change { focusTimer = $0.add(Countdown(duration: Double(session.minutes) * 60, now: Date()), now: Date()) }
    }

    func toggleFocus() { if let focusTimer { toggle(focusTimer) } }

    /// On to the break, or back to work, without waiting for the time to run out.
    func skipPhase() {
        guard let old = focusTimer, var session = focus else { return }
        guard session.advance() else { return endFocus() }
        focus = session
        change {
            $0.remove(old)
            focusTimer = $0.add(Countdown(duration: Double(session.minutes) * 60, now: Date()), now: Date())
        }
    }

    func endFocus() {
        focus = nil
        let old = focusTimer
        focusTimer = nil
        change { if let old { $0.remove(old) } }
    }

    // MARK: Stopwatch

    func toggleWatch() { watch.toggle(now: Date()) }
    func lap() { watch.lap(now: Date()) }
    func resetWatch() { watch.reset() }

    // MARK: Clocks

    static let mostClocks = 4

    func add(_ clock: WorldClock) {
        guard clocks.count < Self.mostClocks, !clocks.contains(clock) else { return }
        clocks.append(clock)
    }

    func remove(_ clock: WorldClock) { clocks.removeAll { $0 == clock } }

    #if DEBUG
    func setLog(rounds: Int) {
        var log = FocusLog()
        for round in 0..<rounds { _ = log.finishRound(at: Date().addingTimeInterval(round < rounds - 1 ? -86_400 : 0)) }
        self.log = log
    }

    func setSample(_ countdowns: [Countdown] = [], mode: Mode = .timer, focus: FocusSession? = nil, clocks: [String] = [], watch: Stopwatch = Stopwatch()) {
        countdowns.forEach { shelf.add($0, now: Date()) }
        self.mode = mode
        self.focus = focus
        focusTimer = focus == nil ? nil : shelf.items.first?.id
        self.clocks = clocks.compactMap(WorldClock.init)
        self.watch = watch
        length = 25
    }
    #endif
}

extension Settings {
    @Stored("timeMode") static var timeMode = TimeModel.Mode.timer
    @Stored("timerPresets") static var timerPresets = TimerPresets.usual.minutes
    @Stored("timerLength") static var timerLength = 10
    @Stored("clocks") static var clocks: [String] = []
    @Stored("repeatsRing") static var repeatsRing = true
    @Stored("focusWork") static var focusWork = 25
    @Stored("focusRest") static var focusRest = 5
    @Stored("focusLongRest") static var focusLongRest = 15
    @Stored("focusRounds") static var focusRounds = 4

    @Stored("focusLog") private static var storedLog = Data()
    static var focusLog: FocusLog {
        get { (try? JSONDecoder().decode(FocusLog.self, from: storedLog)) ?? FocusLog() }
        set { storedLog = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    static var focusPlan: FocusSession.Plan { .init(work: focusWork, rest: focusRest, longRest: focusLongRest, rounds: focusRounds) }
}
