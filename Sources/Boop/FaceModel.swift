import AppKit
import BoopCore

/// Keeps Boop's mood, gaze and blinking up to date. It only publishes real changes, so an idle face costs nothing.
@MainActor
final class FaceModel: ObservableObject {
    @Published private(set) var mood = Mood.awake
    @Published private(set) var gaze = CGPoint.zero
    @Published private(set) var isBlinking = false
    @Published private(set) var isWinking = false
    @Published private(set) var isHopping = false
    @Published private(set) var isTilted = false
    @Published var isPressed = false
    @Published private(set) var power = PowerBudget.pluggedIn
    @Published private(set) var boops = Settings.boops
    @Published var style = Settings.faceStyle { didSet { Settings.faceStyle = style } }
    @Published var outfit = Settings.outfit { didSet { Settings.outfit = outfit } }
    /// Something just earned that hasn't been tried on.
    @Published var gift = Settings.gift { didSet { Settings.gift = gift } }
    /// Of the flat face beside the camera.
    @Published var color = Settings.faceColor { didSet { Settings.faceColor = color } }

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
                try? await Task.sleep(nanoseconds: UInt64(.random(in: self?.power.fidgetPause ?? 2...4) * 1_000_000_000))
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
                await hold(0.15)
                isBlinking = false
                await hold(0.26)
            }
        case .glanceLeft, .glanceRight:
            let before = gaze, glance = CGPoint(x: fidget == .glanceLeft ? -1 : 1, y: 0.25)
            gaze = glance
            await hold(0.9)
            // The pointer may have moved meanwhile, and that matters more.
            if gaze == glance { gaze = before }
        case .lookAround:
            let before = gaze
            for (index, x) in [-1.0, 1, 0].enumerated() {
                let glance = CGPoint(x: x, y: index == 2 ? 0.75 : 0.25)
                gaze = glance
                await hold(0.55)
                if gaze != glance { return } // the pointer moved, and that matters more
            }
            gaze = before
        case .wink:
            isWinking = true
            await hold(0.32)
            isWinking = false
        case .bob:
            for _ in 0..<3 {
                isHopping = true
                await hold(0.14)
                isHopping = false
                await hold(0.2)
            }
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

    func perkUp(for seconds: TimeInterval) {
        feelings.perkUp(now: Date(), for: seconds)
        refresh(again: seconds + 0.05)
    }

    func tryOnGift() {
        guard gift != .none else { return }
        (outfit.extra, outfit.extraColor) = (gift, gift.bestColor)
        gift = .none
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
extension Outfit.Ears: Storable { var title: String { self == .none ? "None" : rawValue.capitalized } }
extension Outfit.Extra: Storable {
    var title: String {
        switch self {
        case .none: return "Nothing"
        case .partyHat: return "Party hat"
        case .wizardHat: return "Wizard hat"
        case .topHat: return "Top hat"
        case .bowTie: return "Bow tie"
        default: return rawValue.capitalized
        }
    }
}

extension Settings {
    @Stored("faceStyle") static var faceStyle = FaceStyle.classic
    @Stored("gift") static var gift = Outfit.Extra.none
    @Stored("faceColor") static var faceColor = Tint.white
    @Stored("coat") private static var coat = Coat.pink
    @Stored("fur") private static var fur = "" // empty for one of the coats
    @Stored("eyes") private static var eyes = Outfit.usualEyes
    @Stored("ears") private static var ears = Outfit.Ears.none
    @Stored("extra") private static var extra = Outfit.Extra.none
    @Stored("extraColor") private static var extraColor = Outfit.usualExtra

    static var outfit: Outfit {
        get { Outfit(coat: coat, fur: Tint(hex: fur), eyes: eyes, ears: ears, extra: extra, extraColor: extraColor) }
        set {
            coat = newValue.coat
            fur = newValue.fur?.hex ?? ""
            (eyes, ears, extra, extraColor) = (newValue.eyes, newValue.ears, newValue.extra, newValue.extraColor)
        }
    }
}
