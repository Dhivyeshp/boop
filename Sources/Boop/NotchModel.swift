import AppKit
import BoopCore
import Combine

/// The sections of the open notch.
enum Page: Int, CaseIterable {
    case music, timer, clips, notes, chat, boop

    /// Pages to type on.
    var takesKeyboard: Bool { self == .notes || self == .chat }
}

/// Everything the notch shows. Views read it; monitors feed it.
@MainActor
final class NotchModel: ObservableObject {
    @Published var geometry: NotchGeometry {
        didSet { updateFace() }
    }
    @Published private(set) var showsFace = Settings.showsFace
    @Published var isExpanded = false {
        didSet {
            guard isExpanded != oldValue else { return }
            if isExpanded {
                calendar.refresh()
                if page == .music { music.catchUp() }
            } else {
                // Checking files can stall on a sleeping disk, so not while opening.
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    self?.clipboard.removeMissingFiles()
                }
            }
        }
    }
    @Published var page: Page = .music {
        didSet { if page == .music, page != oldValue, isExpanded { music.catchUp() } }
    }
    @Published var isDropTarget = false
    @Published private(set) var activity: Activity = .none
    @Published private(set) var battery: BatteryState?
    @Published private(set) var event: UpcomingEvent?
    @Published private(set) var countdown: Countdown?

    let music = MusicMonitor()
    let clipboard = ClipboardMonitor()
    let face = FaceModel()
    let chat = ChatModel()
    let keepAwake = KeepAwake()
    let notes = NotesModel()
    private let batteryMonitor = BatteryMonitor()
    let volumeMonitor = VolumeMonitor()
    private let calendar = CalendarMonitor()
    private let brightness = BrightnessControl()
    private let levelKeys = LevelKeys()
    private var arbiter = ActivityArbiter()
    private var timerTask: Task<Void, Never>?
    private var eventTask: Task<Void, Never>?
    private var powerWatch: AnyCancellable?

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    func start() {
        music.onChange = { [weak self] song in
            self?.arbiter.isMusicPlaying = song?.isPlaying ?? false
            self?.face.setMusic(playing: song?.isPlaying ?? false)
            self?.refreshActivity()
        }
        batteryMonitor.onChange = { [weak self] state in
            guard let self else { return }
            let justPluggedIn = self.battery.map { !$0.isPluggedIn && state.isPluggedIn } ?? false
            let isLow = self.battery.map { BatteryWarning.isDue(from: $0.percent, to: state.percent) } ?? false
            self.battery = state
            self.face.setBattery(state)
            if isLow && !state.isPluggedIn {
                self.keepAwake.set(false)
                self.flash(.lowBattery(percent: state.percent), for: 5)
            }
            if justPluggedIn { self.flash(.charging(percent: state.percent), for: 3) }
        }
        volumeMonitor.onChange = { [weak self] level, muted in
            self?.flash(.volume(level: level, muted: muted), for: 1.5)
        }
        volumeMonitor.onHeadphones = { [weak self] name in
            self?.flash(.headphones(name: name), for: 3)
        }
        calendar.onChange = { [weak self] event in
            guard let self, self.event != event else { return }
            self.event = event
            self.watchEvent()
        }
        levelKeys.onKey = { [weak self] key, fine in self?.pressed(key, fine: fine) ?? false }

        powerWatch = face.$power.sink { [weak self] in self?.clipboard.setInterval($0.clipboardInterval) }
        face.start()
        notes.start()
        updateFace()
        if Settings.hasSeenWelcome { music.start() }
        batteryMonitor.start()
        volumeMonitor.start()
        if Settings.keepsClips { clipboard.start() }
        if Settings.replacesPopUps { levelKeys.start(askForPermission: false) }
        if Settings.showsNextEvent { Task { _ = await calendar.start() } }
    }

    /// Asking a player what is on makes macOS ask for permission, so on the first launch that waits for the end of the tour.
    func finishWelcome() {
        guard !Settings.hasSeenWelcome else { return }
        Settings.hasSeenWelcome = true
        music.start()
    }

    private func pressed(_ key: MediaKey, fine: Bool) -> Bool {
        switch key {
        case .volumeUp, .volumeDown: return volumeMonitor.step(up: key == .volumeUp, fine: fine)
        case .mute: return volumeMonitor.toggleMute()
        case .brightnessUp, .brightnessDown:
            guard let level = brightness.step(up: key == .brightnessUp, fine: fine) else { return false }
            flash(.brightness(level: level), for: 1.5)
            return true
        }
    }

    var openSize: CGSize { NotchGeometry.openSize(hasEvent: event != nil) }

    /// Moves by one page; false at either end.
    func turnPage(by step: Int) -> Bool {
        guard let next = Page(rawValue: page.rawValue + step) else { return false }
        page = next
        return true
    }

    // MARK: Timer

    func startTimer(minutes: Int) { setCountdown(Countdown(duration: Double(minutes) * 60, now: Date())) }

    func toggleTimer() {
        guard var timer = countdown else { return }
        timer.toggle(now: Date())
        setCountdown(timer)
    }

    func addMinute() {
        guard var timer = countdown else { return }
        timer.add(60)
        setCountdown(timer)
    }

    func stopTimer() { setCountdown(nil) }

    private func setCountdown(_ timer: Countdown?) {
        timerTask?.cancel()
        countdown = timer
        arbiter.hasTimer = timer != nil
        refreshActivity()
        guard let timer, !timer.isPaused else { return }
        timerTask = Task { [weak self] in
            // Short naps, so it is right again soon after the Mac has slept.
            while !Task.isCancelled, timer.remaining(at: Date()) > 0 {
                try? await Task.sleep(nanoseconds: UInt64(min(timer.remaining(at: Date()), 5) * 1_000_000_000))
            }
            guard let self, !Task.isCancelled else { return }
            self.setCountdown(nil)
            NSSound(named: "Glass")?.play()
            self.face.finishTimer()
            self.flash(.timerDone, for: 6)
        }
    }

    // MARK: Event

    /// Wakes up when the heads-up starts and ends, then looks for the next event.
    private func watchEvent() {
        eventTask?.cancel()
        arbiter.eventStart = event?.start
        refreshActivity()
        guard let start = event?.start else { return }
        eventTask = Task { [weak self] in
            while !Task.isCancelled, let change = HeadsUp.nextChange(for: start, at: Date()) {
                // Short naps, so it is right again soon after the Mac has slept.
                try? await Task.sleep(nanoseconds: UInt64((min(change.timeIntervalSinceNow, 30) + 0.05).magnitude * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.refreshActivity()
            }
            if !Task.isCancelled { self?.calendar.refresh() }
        }
    }

    // MARK: Settings

    func setReplacesPopUps(_ on: Bool) {
        Settings.replacesPopUps = on
        if on { levelKeys.start(askForPermission: true) } else { levelKeys.stop() }
    }

    func setShowsFace(_ on: Bool) {
        Settings.showsFace = on
        showsFace = on
        updateFace()
    }

    /// Without a real notch, the face would sit on top of the menu bar all day.
    private func updateFace() {
        arbiter.hasFace = showsFace && geometry.hasNotch
        refreshActivity()
    }

    func setKeepsClips(_ on: Bool) {
        Settings.keepsClips = on
        if on { clipboard.start() } else { clipboard.stop() }
    }

    /// Returns false if the calendar was refused.
    func setShowsNextEvent(_ on: Bool) async -> Bool {
        guard on else {
            Settings.showsNextEvent = false
            calendar.stop()
            return true
        }
        Settings.showsNextEvent = await calendar.start()
        return Settings.showsNextEvent
    }

    // MARK: Activity

    private func flash(_ activity: Activity, for seconds: TimeInterval) {
        arbiter.show(activity, for: seconds, now: Date())
        refreshActivity()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((seconds + 0.05) * 1_000_000_000))
            self?.refreshActivity()
        }
    }

    private func refreshActivity() {
        let next = arbiter.current(at: Date())
        if next != activity { activity = next }
    }

    #if DEBUG
    /// A model with made-up contents, for snapshots.
    static func sample(activity: Activity = .none, song: NowPlaying? = nil, event: UpcomingEvent? = nil, artwork: NSImage? = nil,
                       countdown: Countdown? = nil) -> NotchModel {
        let geometry = NotchGeometry(screen: CGRect(x: 0, y: 0, width: 1512, height: 982),
                                     topInset: 32, leftWidth: 663, rightWidth: 664)
        let model = NotchModel(geometry: geometry)
        model.activity = activity
        model.event = event
        model.countdown = countdown
        model.battery = BatteryState(percent: 82, isPluggedIn: false)
        model.music.setSample(song, artwork: artwork)
        model.volumeMonitor.setSample([("MacBook Speakers", "laptopcomputer"), ("AirPods Pro", "headphones")], level: 0.6)
        return model
    }
    #endif
}

/// Whatever needs a permission or sees something private is off until chosen.
enum Settings {
    static var replacesPopUps: Bool {
        get { UserDefaults.standard.bool(forKey: "replacesPopUps") }
        set { UserDefaults.standard.set(newValue, forKey: "replacesPopUps") }
    }
    static var keepsClips: Bool {
        get { UserDefaults.standard.bool(forKey: "keepsClips") }
        set { UserDefaults.standard.set(newValue, forKey: "keepsClips") }
    }
    /// On unless turned off, so it is stored the other way round.
    static var showsFace: Bool {
        get { !UserDefaults.standard.bool(forKey: "hidesFace") }
        set { UserDefaults.standard.set(!newValue, forKey: "hidesFace") }
    }
    static var hasSeenWelcome: Bool {
        get { UserDefaults.standard.bool(forKey: "hasSeenWelcome") }
        set { UserDefaults.standard.set(newValue, forKey: "hasSeenWelcome") }
    }
    static var boops: Int {
        get { UserDefaults.standard.integer(forKey: "boops") }
        set { UserDefaults.standard.set(newValue, forKey: "boops") }
    }
    static var showsNextEvent: Bool {
        get { UserDefaults.standard.bool(forKey: "showsNextEvent") }
        set { UserDefaults.standard.set(newValue, forKey: "showsNextEvent") }
    }
}
