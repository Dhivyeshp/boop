import AppKit
import BoopCore

/// Keeps Boop's mood, gaze and blinking up to date. It only publishes real changes, so an idle face costs nothing.
@MainActor
final class FaceModel: ObservableObject {
    @Published private(set) var mood = Mood.awake
    @Published private(set) var gaze = CGPoint.zero
    @Published private(set) var isBlinking = false
    @Published private(set) var isHopping = false
    @Published private(set) var isTilted = false
    @Published var isPressed = false
    @Published private(set) var power = PowerBudget.pluggedIn
    @Published private(set) var boops = Settings.boops
    @Published var style = Settings.faceStyle { didSet { Settings.faceStyle = style } }
    @Published var coat = Settings.coat { didSet { Settings.coat = coat } }

    private var feelings = Feelings(now: Date())
    private var bedtime: Timer?
    private var isScreenOn = true
    private var isPluggedIn = true // Macs without a battery always are
    private let pop = NSSound(named: "Pop") // kept, so a boop doesn't wait for the disk
    private var blinking: Task<Void, Never>?

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePower(isScreenOn: false) }
        }
        workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePower(isScreenOn: true) }
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePower() }
        }
        updatePower()
        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        bedtime = timer
        blinking = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: .random(in: 2_500_000_000...6_500_000_000))
                guard let self, !Task.isCancelled else { return }
                guard self.mood == .awake || self.mood == .tired, self.power.idle > 0 else { continue }
                await self.act(out: self.mood == .tired ? .blink : .pick(.random(in: 0..<1)))
            }
        }
    }

    private func act(out fidget: Fidget) async {
        func hold(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
        switch fidget {
        case .blink, .blinkTwice:
            for _ in 0..<(fidget == .blink ? 1 : 2) {
                isBlinking = true
                await hold(0.13)
                isBlinking = false
                await hold(0.12)
            }
        case .glanceLeft, .glanceRight:
            let before = gaze, glance = CGPoint(x: fidget == .glanceLeft ? -1 : 1, y: 0.25)
            gaze = glance
            await hold(0.9)
            // The pointer may have moved meanwhile, and that matters more.
            if gaze == glance { gaze = before }
        case .hop:
            isHopping = true
            await hold(0.16)
            isHopping = false
        case .tilt:
            isTilted = true
            await hold(1.1)
            isTilted = false
        }
    }

    private func updatePower(isScreenOn: Bool? = nil) {
        self.isScreenOn = isScreenOn ?? self.isScreenOn
        let next = PowerBudget(isPluggedIn: isPluggedIn, isLowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, isScreenOn: self.isScreenOn)
        if next != power { power = next }
    }

    // MARK: What happens to Boop

    func setMusic(playing: Bool) {
        feelings.isMusicPlaying = playing
        feelings.stir(now: Date())
        refresh()
    }

    func setBattery(_ state: BatteryState) {
        feelings.batteryPercent = state.percent
        feelings.isCharging = state.isPluggedIn
        isPluggedIn = state.isPluggedIn
        updatePower()
        refresh()
    }

    func finishTimer() {
        feelings.finishTimer(now: Date())
        refresh(again: 6.05)
    }

    func boop() {
        feelings.boop(now: Date())
        boops += 1
        Settings.boops = boops
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        if Settings.playsSounds {
            pop?.stop()
            pop?.volume = 0.25
            pop?.play()
        }
        refresh(again: 0.75)
        refresh(after: 2.6) // laughing takes longer
    }

    /// A file is being dragged toward the notch, or no longer is.
    func setOffered(_ isOffered: Bool) {
        guard feelings.isOffered != isOffered else { return }
        feelings.isOffered = isOffered
        feelings.stir(now: Date())
        refresh()
    }

    /// Called as the pointer moves; `eyes` is where the face is on screen.
    func look(at pointer: CGPoint, from eyes: CGPoint) {
        feelings.stir(now: Date())
        if mood == .asleep || mood == .yawning { refresh() }
        let next = Gaze.toward(pointer, from: eyes)
        if next != gaze { gaze = next }
    }

    private func refresh() {
        let next = feelings.mood(at: Date())
        if next == .asleep, mood != .asleep, mood != .yawning {
            mood = .yawning
            refresh(after: 1.8)
            return
        }
        if next != mood { mood = next }
    }

    private func refresh(again seconds: TimeInterval) {
        refresh()
        refresh(after: seconds)
    }

    private func refresh(after seconds: TimeInterval) {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            self?.refresh()
        }
    }

    #if DEBUG
    func setSample(_ mood: Mood, gaze: CGPoint = .zero, style: FaceStyle = .classic) {
        self.style = style
        self.mood = mood
        self.gaze = gaze
        boops = 12
    }
    #endif
}

/// How the flat face beside the camera is drawn.
enum FaceStyle: String, CaseIterable, Storable {
    case classic, round, sparkly, cat
    var title: String { rawValue.capitalized }
}

extension Coat: Storable {}

extension Settings {
    @Stored("faceStyle") static var faceStyle = FaceStyle.classic
    @Stored("coat") static var coat = Coat.pink
}
