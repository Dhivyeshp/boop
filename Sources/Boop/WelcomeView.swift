import BoopCore
import SwiftUI

/// Says hello, lets people find the notch themselves, and explains each permission before macOS asks for it.
struct WelcomeView: View {
    enum Step: Int, CaseIterable { case hello, find, give, choose, done }

    @ObservedObject var model: NotchModel
    @State var step = Step.hello
    @State private var hasFoundNotch = false
    @State private var hasGivenFile = false
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var isStill
    @Environment(\.accessibilityReduceTransparency) private var isOpaque

    init(model: NotchModel, step: Step = .hello, finish: @escaping () -> Void) {
        self.model = model
        _step = State(initialValue: step)
        self.finish = finish
    }

    private var place: String { model.geometry.hasNotch ? "notch" : "top center of your screen" }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: model.face.boop) {
                CharacterView(face: model.face).frame(width: step == .choose ? 130 : 250).contentShape(Rectangle())
            }
            .buttonStyle(SquishStyle(face: model.face))
            .help("Boop")
            .frame(height: step == .choose ? 92 : 220)

            VStack(spacing: 10) {
                Text(title).font(.system(size: 26, weight: .semibold))
                Text(words).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7)).lineSpacing(3)
                if step == .give, !hasGivenFile { TourFile(click: model.face.boop).padding(.top, 14) }
                if step == .choose { Choices(model: model).padding(.top, 10) }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .id(step)
            .transition(.opacity)
            Spacer(minLength: 0)
            footer
        }
        .padding(.horizontal, 36)
        .padding(.top, 28)
        .padding(.bottom, 26)
        .frame(width: GlassWindow.tourSize.width, height: GlassWindow.tourSize.height)
        .background {
            ZStack {
                BehindWindowBlur()
                Color.black.opacity(isOpaque ? 1 : 0.42)
                RadialGradient(colors: [.white.opacity(0.13), .clear], center: UnitPoint(x: 0.2, y: -0.1), startRadius: 0, endRadius: 460)
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
        .animation(isStill ? nil : .spring(response: 0.45, dampingFraction: 0.85), value: step)
        .onChange(of: model.isExpanded) { isOpen in
            guard isOpen, step == .find, !hasFoundNotch else { return }
            hasFoundNotch = true
            model.face.boop()
        }
        .onChange(of: model.dropped) { files in
            guard step == .give else { return }
            hasGivenFile = !files.isEmpty
            if hasGivenFile { model.face.boop() }
        }
        .onChange(of: step) { model.awaitsFile = $0 == .give }
        .onAppear { model.awaitsFile = step == .give }
        .onDisappear { model.awaitsFile = false }
    }

    private var title: String {
        switch step {
        case .hello: return "Hi, I'm Boop!"
        case .find: return hasFoundNotch ? "You found me!" : "Come and find me"
        case .give: return hasGivenFile ? "Got it!" : "Hand me a file"
        case .choose: return "What should I do?"
        case .done: return "That's it!"
        }
    }

    private var words: String {
        switch step {
        case .hello:
            return "I live in your \(model.geometry.hasNotch ? "notch" : "menu bar"). I play your music, keep time and hold on to your things.\nGo on, give me a boop."
        case .find:
            return hasFoundNotch
                ? "Swipe sideways with two fingers to turn my pages."
                : "Move your pointer to the \(place) and wait a moment."
        case .give:
            return hasGivenFile
                ? "Drag it out again wherever you need it. The three dots on it send it by AirDrop, make it smaller or zip it."
                : "Drag this one to the \(place) and let go. Photos, videos, folders: I hold on to anything."
        case .choose: return "Turn on what you like. You can always change it in my settings."
        case .done:
            return "Play something in Music or Spotify and I'll dance. macOS will ask if I may control the player, for the cover and the buttons.\n\n"
                + "Finish focus rounds and I earn hats.\n\nMy menu and settings are at the top right of your screen."
        }
    }

    private var footer: some View {
        ZStack {
            HStack(spacing: 7) {
                ForEach(Step.allCases, id: \.self) { dot in
                    Capsule().fill(.white.opacity(dot == step ? 1 : 0.28)).frame(width: dot == step ? 18 : 6, height: 6)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step.rawValue + 1) of \(Step.allCases.count)")
            HStack {
                if let previous = Step(rawValue: step.rawValue - 1) {
                    Button("Back") { step = previous }.buttonStyle(.plain).foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                Button {
                    if let next = Step(rawValue: step.rawValue + 1) { step = next } else { finish() }
                } label: {
                    Text(step == .done ? "Start" : (step == .find && !hasFoundNotch) || (step == .give && !hasGivenFile) ? "Skip" : "Continue")
                        .foregroundStyle(.black).padding(.horizontal, 20).frame(height: 34)
                        .background(Capsule().fill(.white)).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
        }
        .font(.system(size: 13, weight: .semibold))
    }
}

/// Something to practise with.
private struct TourFile: View {
    let click: () -> Void
    private let file: URL = {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("Hello from Boop.txt")
        try? Data("Thanks for the file!\n".utf8).write(to: file)
        return file
    }()

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: "doc.text.fill").font(.system(size: 26))
            Text(file.lastPathComponent).font(.system(size: 11, weight: .medium))
        }
        .frame(width: 150, height: 76)
        .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), strength: 0.6))
        .overlay(FilesHandle(urls: [file], isForBoop: true, click: click))
        .help("Drag me to Boop")
    }
}

/// The switches that matter most, for the tour and the settings.
struct Choices: View {
    let model: NotchModel
    @State private var keepsClips = Settings.keepsClips
    @State private var replacesPopUps = Settings.replacesPopUps
    @State private var showsNextEvent = Settings.showsNextEvent
    @State private var opensAtLogin = LoginItem.isOn
    @State private var problem: String?
    @StateObject private var assistant = AssistantSwitch()

    var body: some View {
        VStack(spacing: 0) {
            row("doc.on.clipboard", "Keep what I copy", "The last \(ClipHistory.limit) things, gone when Boop quits. Skips passwords from password managers.", $keepsClips)
            Divider().overlay(.white.opacity(0.1))
            row("calendar", "Show my next event", "macOS asks for your calendar. It is only read on this Mac.", $showsNextEvent)
            Divider().overlay(.white.opacity(0.1))
            row("speaker.wave.2.fill", "Volume and brightness in the notch", Settings.replacesPopUps && !AXIsProcessTrusted() ? "Waiting for you to allow Boop in Privacy & Security, Accessibility."
                : "Needs Accessibility, to catch those keys before macOS does.", $replacesPopUps)
            Divider().overlay(.white.opacity(0.1))
            if AssistantSetup.isInstalled {
                row("sparkles", "Tell me when Claude Code is done", assistant.problem ?? "Or waits for your OK. Adds three hooks to its settings file.",
                    Binding(get: { assistant.isOn }, set: { assistant.set($0) }))
                Divider().overlay(.white.opacity(0.1))
            }
            row("power", "Open at login", "So I'm there when your Mac starts.", $opensAtLogin)
        }
        .padding(.horizontal, 14)
        .background(GlassPane(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), strength: 0.6))
        .onChange(of: keepsClips) { model.setKeepsClips($0) }
        .onChange(of: replacesPopUps) { model.setReplacesPopUps($0) }
        .onChange(of: showsNextEvent) { on in
            guard on != Settings.showsNextEvent else { return }
            Task {
                guard await !model.setShowsNextEvent(on) else { return }
                showsNextEvent = false
                problem = "Allow it in System Settings, Privacy & Security, Calendars."
            }
        }
        .onChange(of: opensAtLogin) { on in
            guard on != LoginItem.isOn else { return }
            do { try LoginItem.set(on) } catch {
                opensAtLogin = false
                problem = "macOS didn't allow opening at login."
            }
        }
        if let problem { Text(problem).font(.system(size: 12)).foregroundStyle(.orange) }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 15, weight: .medium)).frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .accessibilityLabel(title)
        .accessibilityHint(detail)
        .padding(.vertical, 9)
    }
}
