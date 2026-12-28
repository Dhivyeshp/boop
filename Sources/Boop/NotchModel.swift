import AppKit
import BoopCore
import Combine

/// The sections of the open notch.
enum Page: String, CaseIterable, Storable {
    case music, timer, today, clips, notes, chat, tools, boop

    var title: String {
        switch self {
        case .music: return "Now playing"
        case .timer: return "Time"
        case .today: return "Today"
        case .clips: return "Copied"
        case .notes: return "Notes"
        case .chat: return "Ask Claude"
        case .tools: return "Tools"
        case .boop: return "Boop"
        }
    }

    var symbol: String {
        switch self {
        case .music: return "music.note"
        case .timer: return "timer"
        case .today: return "calendar"
        case .clips: return "doc.on.clipboard"
        case .notes: return "note.text"
        case .chat: return "bubble.left"
        case .tools: return "square.grid.2x2"
        case .boop: return "face.smiling"
        }
    }

    static var order: PageOrder {
        get { PageOrder(known: allCases.map(\.rawValue), stored: Settings.pageOrder, hidden: Settings.hiddenPages) }
        set {
            Settings.pageOrder = newValue.all
            Settings.hiddenPages = Array(newValue.hidden)
        }
    }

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
    @Published private(set) var pages = Page.order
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
    let time = TimeModel()
    let tools = ToolsModel()
    let alerts = Alerts()
    let updater = Updater()
    let volumeMonitor = VolumeMonitor()
    let calendar = CalendarMonitor()
    private let brightness = BrightnessControl()
    private let levelKeys = LevelKeys()
    private var arbiter = ActivityArbiter()
    private var eventTask: Task<Void, Never>?
    var onSettings: (() -> Void)?
    private var peeked: String?
    private var powerWatch: AnyCancellable?

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    func start() {
        music.onChange = { [weak self] song in
            self?.arbiter.isMusicPlaying = song?.isPlaying ?? false
            self?.peek(at: song)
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
            if justPluggedIn { self.flash(.charging(percent: state.percent, detail: state.detail), for: 3) }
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
        tools.say = { [weak self] in self?.flash(.notice(symbol: $0, text: $1), for: 4) }
        alerts.say = tools.say
        updater.onFind = { [weak self] in self?.flash(.notice(symbol: "sparkles", text: "Boop \($0.version) is out"), for: 6) }
        alerts.onDownload = { [weak self] in
            self?.arbiter.download = $0
            self?.refreshActivity()
        }
        alerts.onQuarterHour = { [weak self] in
            guard Settings.alertsDevices, let tools = self?.tools else { return }
            Task { await tools.refreshDevices() }
        }
        time.onChange = { [weak self] in self?.timerChanged() }
        time.onRing = { [weak self] in self?.rang($0, isReminder: $1) }
        levelKeys.onKey = { [weak self] key, fine in self?.pressed(key, fine: fine) ?? false }

        powerWatch = face.$power.sink { [weak self] in
            self?.clipboard.setInterval($0.clipboardInterval)
            self?.alerts.setSaving($0 != .pluggedIn)
        }
        face.start()
        notes.start()
        updateFace()
        if Settings.hasSeenWelcome { music.start() }
        batteryMonitor.start()
        alerts.start()
        updater.start()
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
    /// Says what the song is called when it changes.
    private func peek(at song: NowPlaying?) {
        defer { peeked = song?.trackID ?? peeked }
        guard Settings.peeksAtSongs, !isExpanded, let song, song.isPlaying, let peeked, peeked != song.trackID, !song.title.isEmpty else { return }
        flash(.songTitle(song.title), for: 3)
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

    var openSize: CGSize { NotchGeometry.openSize(Settings.size, hasEvent: event != nil) }
        if Settings.showsTasks { Task { _ = await calendar.startTasks() } }

    /// Changes the order of the pages, or which of them there are.
    func arrangePages(_ change: (inout PageOrder) -> Void) {
        change(&pages)
        Page.order = pages
        if !pages.visible.contains(page.rawValue), let first = pages.visible.first.flatMap(Page.init) { page = first }
    }

    /// Moves by one page; false at either end.
    func turnPage(by step: Int) -> Bool {
        guard let next = pages.neighbor(of: page.rawValue, by: step).flatMap(Page.init) else { return false }
        page = next
        return true
    }

    // MARK: Timer

    private func timerChanged() {
        countdown = time.shelf.leading(at: Date())?.countdown
        arbiter.hasTimer = countdown != nil
        refreshActivity()
    }

    private func rang(_ message: String, isReminder: Bool) {
        NSSound(named: "Glass")?.play()
        if !isReminder { face.finishTimer() }
        flash(message == "Done" ? .timerDone : .notice(symbol: "bell.fill", text: message), for: 6)
    }

    // MARK: From one page to another

    func ask(about text: String) {
        chat.topic = text
        page = .chat
    }

    func addToNote(_ text: String) {
        notes.append(text)
        page = .notes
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
    /// Brings everything in line after a setting changed. Doing it twice is harmless.
    func settingsChanged() {
        objectWillChange.send()
        alerts.sync()
        clipboard.save()
        calendar.refresh()
        updateFace()
        onSettings?()
    }

    /// Something from another app or a script.
    func show(_ notice: OutsideNotice) {
        let isKnown = NSImage(systemSymbolName: notice.symbol, accessibilityDescription: nil) != nil
        flash(.notice(symbol: isKnown ? notice.symbol : "bell.fill", text: notice.text), for: notice.seconds)
    }

        arbiter.isQuiet = Settings.isMinimal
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
    func setShowsTasks(_ on: Bool) async -> Bool {
        guard on else {
            Settings.showsTasks = false
            calendar.stopTasks()
            return true
        }
        Settings.showsTasks = await calendar.startTasks()
        return Settings.showsTasks
    }

    /// macOS asks only once, so after a refusal the way leads through its settings.
    func askForEvents() {
        Task { if await !setShowsNextEvent(true) { SystemPane.calendars.open() } }
    }

    func askForTasks() {
        Task { if await !setShowsTasks(true) { SystemPane.reminders.open() } }
    }

}
        model.time.setSample([countdown].compactMap { $0 })
