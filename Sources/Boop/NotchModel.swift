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
                time.noticed()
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
    @Published private(set) var pages = Page.order
    @Published var isDropTarget = false
    /// What is being dragged is over the part that sends it.
    @Published var isOverAirDrop = false
    /// The welcome tour waits for a file, dragged from its own window.
    @Published var awaitsFile = false
    /// The last files dropped here.
    @Published private(set) var dropped: [URL] = []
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
    let time = TimeModel()
    let tools = ToolsModel()
    let alerts = Alerts()
    let updater = Updater()
    private let batteryMonitor = BatteryMonitor()
    let volumeMonitor = VolumeMonitor()
    let calendar = CalendarMonitor()
    private let brightness = BrightnessControl()
    private let levelKeys = LevelKeys()
    private var arbiter = ActivityArbiter()
    private var tasks = LiveTasks()
    private var shellWatches: [Int32: DispatchSourceProcess] = [:]
    private var eventTask: Task<Void, Never>?
    var onSettings: (() -> Void)?
    /// Opens the settings window.
    var openSettings: (() -> Void)?
    private var peeked: String?
    private var powerWatch: AnyCancellable?

    init(geometry: NotchGeometry) {
        self.geometry = geometry
        tools.mirror.onChange = { [weak self] isOn, needsNotch in
            guard let self else { return }
            if self.isMirrorOn != isOn { self.isMirrorOn = isOn }
            self.staysOpen = needsNotch
        }
    }

    /// The notch grows while the mirror is on.
    @Published private(set) var isMirrorOn = false
    /// The pointer leaving doesn't close the notch, so there is time to look in the mirror or to allow the camera.
    private(set) var staysOpen = false

    func start() {
        music.onChange = { [weak self] song in
            self?.peek(at: song)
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
        tools.say = { [weak self] in self?.flash(.notice(symbol: $0, text: $1), for: 4) }
        alerts.say = tools.say
        updater.onFind = { [weak self] in self?.flash(.notice(symbol: "sparkles", text: "Boop \($0.version) is out"), for: 6) }
        updater.isQuiet = { [weak self] in
            guard let self, Settings.hasSeenWelcome else { return false }
            return QuietMoment(idle: Alerts.idle, isNotchOpen: self.isExpanded, isTiming: self.time.isBusy, isKeepingAwake: self.keepAwake.isOn, hasDraft: !self.chat.draft.isEmpty)
                .isQuiet(after: Settings.updateStillness)
        }
        if Settings.updatedQuietly {
            Settings.updatedQuietly = false
            flash(.notice(symbol: "sparkles", text: "Updated to Boop \(Updater.current)"), for: 6)
        }
        alerts.onDownload = { [weak self] in
            self?.arbiter.download = $0
            self?.refreshActivity()
        }
        alerts.onQuarterHour = { [weak self] in
            guard Settings.alertsDevices, let tools = self?.tools else { return }
            Task { await tools.refreshDevices() }
        }
        time.onChange = { [weak self] in self?.timerChanged() }
        time.onEarn = { [weak self] in self?.earned($0) }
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
        if Settings.showsTasks { Task { _ = await calendar.startTasks() } }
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

    var openSize: CGSize {
        isMirrorOn ? NotchGeometry.mirrorSize(Settings.size, top: geometry.notch.height, margin: 20)
            : NotchGeometry.openSize(Settings.size, hasEvent: event != nil)
    }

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

    /// After the message that the round is over.
    private func earned(_ extra: Outfit.Extra) {
        face.gift = extra
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_200_000_000)
            self?.say("I got a \(extra.title.lowercased())!", for: 6)
        }
    }

    /// Something Boop says itself, wide awake.
    private func say(_ text: String, for seconds: TimeInterval) {
        face.perkUp(for: seconds)
        flash(.says(text), for: seconds)
    }

    /// Forgets the last ones, between two tests.
    func dropWasTried() { dropped = [] }

    /// Files dropped on the notch. Without AirDrop on this Mac they are kept, rather than lost.
    func take(_ files: [URL], forAirDrop: Bool) {
        guard !files.isEmpty else { return }
        dropped = files
        if forAirDrop, ClipSharing.shared.airDrop(files) { return }
        clipboard.add(files: files)
        page = .clips
    }

    // MARK: Long commands

    /// A command started or ended in a terminal.
    func follow(_ url: URL) {
        guard let change = tasks.take(url, now: Date()) else { return }
        switch change {
        case let .started(task):
            // The shell may be closed before the command is done.
            let watch = DispatchSource.makeProcessSource(identifier: task.shell, eventMask: .exit, queue: .main)
            watch.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.drop(shell: task.shell) } }
            shellWatches[task.shell] = watch
            watch.resume()
            if kill(task.shell, 0) != 0 { drop(shell: task.shell) }
        case let .finished(task, worked):
            drop(shell: task.shell)
            say(change.text, for: worked ? 5 : 8)
        }
        tasksChanged()
    }

    private func drop(shell: Int32) {
        shellWatches.removeValue(forKey: shell)?.cancel()
        tasks.remove(shell: shell)
        tasksChanged()
    }

    private func tasksChanged() {
        arbiter.task = tasks.running.last.map { .task(name: $0.name, start: $0.start) }
        refreshActivity()
    }

    /// Claude Code is done, or waits for something.
    func show(_ news: AssistantNews) {
        say(news.text, for: news.seconds)
        if Settings.playsSounds { NSSound(named: "Tink")?.play() }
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

    func setShowsFace(_ on: Bool) {
        Settings.showsFace = on
        showsFace = on
        updateFace()
    }

    /// Without a real notch, the face would sit on top of the menu bar all day.
    private func updateFace() {
        arbiter.hasFace = showsFace && geometry.hasNotch
        arbiter.isQuiet = Settings.isMinimal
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
        model.time.setSample([countdown].compactMap { $0 })
        model.battery = BatteryState(percent: 82, isPluggedIn: false)
        model.music.setSample(song, artwork: artwork)
        model.volumeMonitor.setSample([("MacBook Speakers", "laptopcomputer"), ("AirPods Pro", "headphones")], level: 0.6)
        return model
    }
    #endif
}
