import BoopCore
import SwiftUI

/// Hangs from the top center: flared where it meets the screen edge, round at the bottom.
///
/// The size is part of the shape, so opening redraws one path and never lays out the contents again.
struct NotchShape: Shape {
    var size: CGSize
    var flare: CGFloat
    var radius: CGFloat

    var animatableData: AnimatablePair<CGSize.AnimatableData, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(size.animatableData, AnimatablePair(flare, radius)) }
        set {
            size.animatableData = newValue.first
            flare = newValue.second.first
            radius = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let width = max(size.width, 0), height = max(size.height, 0)
        let flare = min(max(self.flare, 0), height / 2)
        let radius = min(max(self.radius, 0), height - flare, width / 2)
        let left = rect.midX - width / 2, right = left + width, top = rect.minY, bottom = top + height
        var path = Path()
        path.move(to: CGPoint(x: left - flare, y: top))
        path.addQuadCurve(to: CGPoint(x: left, y: top + flare), control: CGPoint(x: left, y: top))
        path.addLine(to: CGPoint(x: left, y: bottom - radius))
        path.addQuadCurve(to: CGPoint(x: left + radius, y: bottom), control: CGPoint(x: left, y: bottom))
        path.addLine(to: CGPoint(x: right - radius, y: bottom))
        path.addQuadCurve(to: CGPoint(x: right, y: bottom - radius), control: CGPoint(x: right, y: bottom))
        path.addLine(to: CGPoint(x: right, y: top + flare))
        path.addQuadCurve(to: CGPoint(x: right + flare, y: top), control: CGPoint(x: right, y: top))
        path.closeSubpath()
        return path
    }
}

private enum Motion {
    /// Opening has a slight bounce. Closing has none: it would dip inside the real notch.
    static func open(bounce: Double) -> Animation { .spring(response: 0.42, dampingFraction: 1 - bounce) }
    /// For Reduce Motion: there and gone, with nothing swinging.
    static let still = Animation.easeOut(duration: 0.12)
    static let close = Animation.spring(response: 0.36, dampingFraction: 1)
    static let activity = Animation.spring(response: 0.4, dampingFraction: 0.86)

    /// Contents wait for room before they appear, and leave before the shape reaches them.
    static let contentsIn = Animation.easeOut(duration: 0.26).delay(0.07)
    static let contentsOut = Animation.easeOut(duration: 0.12)
    static let closed = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.16)),
        removal: .opacity.animation(.easeOut(duration: 0.08)))
}

struct NotchView: View {
    @ObservedObject var model: NotchModel
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        let expanded = model.openSize
        let shape = NotchShape(size: model.isExpanded ? expanded : model.geometry.closedSize(for: model.activity),
                               flare: model.isExpanded ? 12 : 5, radius: model.isExpanded ? Settings.corners : 10)
        ZStack(alignment: .top) {
            Backdrop(shape: shape, music: model.music, size: expanded, isVisible: model.isExpanded,
                     theme: Settings.theme, color: Color(Settings.notchColor.behindText), darkness: Settings.darkness)
            // Always there, only hidden: building it at the moment of opening held up the first frames.
            ExpandedView(model: model, music: model.music, clipboard: model.clipboard)
                .frame(width: expanded.width, height: expanded.height)
                .compositingGroup() // fades as one picture, not piece by piece
                .scaleEffect(model.isExpanded ? 1 : 0.94, anchor: .top)
                .opacity(model.isExpanded ? 1 : 0)
                .animation(model.isExpanded ? Motion.contentsIn : Motion.contentsOut, value: model.isExpanded)
                .allowsHitTesting(model.isExpanded)
                .accessibilityHidden(!model.isExpanded)
            if !model.isExpanded {
                ClosedView(activity: model.activity, notch: model.geometry.notch, hasCamera: model.geometry.hasNotch, isFaceCentered: model.geometry.isFaceCentered(for: model.activity), countdown: model.countdown, event: model.event, music: model.music, face: model.face, showsFace: model.showsFace)
                    .compositingGroup()
                    .transition(Motion.closed)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipShape(shape)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .environment(\.accent, Color(Settings.accent.onBlack))
        .symbolRenderingMode(.monochrome) // icons take exactly the color they are given
        .animation(isStill ? Motion.still : model.isExpanded ? Motion.open(bounce: Settings.bounce) : Motion.close, value: model.isExpanded)
        .animation(isStill ? Motion.still : Motion.activity, value: model.activity)
        .animation(isStill ? Motion.still : Motion.activity, value: model.event == nil)
        .animation(isStill ? Motion.still : Motion.activity, value: model.isMirrorOn)
        .animation(isStill ? nil : .spring(response: 0.36, dampingFraction: 0.86), value: model.page)
    }
}

/// Dark glass with a soft light in one corner, in the cover's color. It is the same on every page, so nothing lights up on the way past. It is solid black at the top, and all over
/// while closed, so it can't be told apart from the real notch.
private struct Backdrop: View {
    let shape: NotchShape
    @ObservedObject var music: MusicMonitor
    let size: CGSize
    let isVisible: Bool
    let theme: Theme
    let color: Color
    let darkness: Double
    @Environment(\.accessibilityReduceTransparency) private var isReduced
    @Environment(\.colorSchemeContrast) private var contrast

    /// A color of one's own hides what is behind it as well as black does.
    private var isColored: Bool { theme == .color && contrast != .increased }
    private var isOpaque: Bool { isReduced || theme == .black || contrast == .increased }
    /// An outline that is seen at a glance, for those who asked for more contrast.
    private var edge: Double { contrast == .increased ? 1 : 0.5 }

    private var tint: Color {
        if theme == .album { return music.tint.opacity(music.artwork == nil ? 0.08 : 0.42) }
        if theme == .black || theme == .color { return .clear }
        return music.artwork == nil ? .white.opacity(0.07) : music.tint.opacity(0.2)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if isColored {
                // Black beside the camera, so the notch still grows out of it.
                LinearGradient(stops: [.init(color: .black, location: 0.1), .init(color: color, location: 0.62)], startPoint: .top, endPoint: .bottom)
                    .frame(width: size.width + 32, height: size.height)
            } else if !isOpaque {
                BehindWindowBlur().frame(width: size.width, height: size.height)
                LinearGradient(stops: [.init(color: .black, location: 0.16), .init(color: .black.opacity(min(0.56 * darkness, 1)), location: 0.5),
                                       .init(color: .black.opacity(min(0.34 * darkness, 1)), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: size.width + 32, height: size.height)
            }
            // Clears as the notch opens and is back before it has closed. The outline comes from the clip
            // around everything, so this fade can keep its own time without the edges drifting apart.
            Color.black
                .opacity(isVisible && (!isOpaque || isColored) ? 0 : 1)
                .animation(.easeOut(duration: isVisible ? 0.35 : 0.14), value: isVisible)
            Group {
                RadialGradient(colors: [tint, .clear],
                               center: UnitPoint(x: 0.18, y: 1.1), startRadius: 0, endRadius: size.width * 0.7)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: .black, location: 0.6)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: size.width, height: size.height)
                    .animation(.easeInOut(duration: 0.5), value: tint)
                shape.stroke(LinearGradient(stops: [.init(color: .clear, location: 0.1), .init(color: .white.opacity(0.18), location: 0.4),
                                                    .init(color: .white.opacity(edge), location: 0.8)],
                                            startPoint: .top, endPoint: .bottom), lineWidth: 1.6)
            }
            .opacity(isVisible ? 1 : 0)
        }
        .allowsHitTesting(false)
    }
}

// MARK: Closed

private struct ClosedView: View {
    let activity: Activity
    let notch: CGSize
    let hasCamera: Bool
    let isFaceCentered: Bool
    let countdown: Countdown?
    let event: UpcomingEvent?
    @ObservedObject var music: MusicMonitor
    @ObservedObject var face: FaceModel
    let showsFace: Bool

    var body: some View {
        if isFaceCentered { middle.transition(Self.pop) } else { sides }
    }

    /// The face alone, below the camera if there is one.
    private var middle: some View {
        FaceView(face: face, size: 16)
            .overlay(alignment: .trailing) { if face.mood == .asleep { SnoreView(power: face.power).offset(x: 18, y: -3) } }
            .frame(width: notch.width, height: 28)
            .padding(.top, hasCamera ? notch.height - 6 : 0)
    }

    private var sides: some View {
        HStack(spacing: 0) {
            // In a stack, a side keeps its width even with nothing in it.
            ZStack { leading.id(kind).transition(Self.pop) }.frame(width: activity.wingWidth)
            Color.clear.frame(width: notch.width) // the camera
            ZStack { trailing.id(kind).transition(Self.pop) }.frame(width: activity.wingWidth)
        }
        .frame(height: notch.height)
        .font(.system(size: 12, weight: .semibold))
        .accessibilityElement(children: .combine)
        .foregroundStyle(.white)
    }

    private static let pop = AnyTransition.scale(scale: 0.4).combined(with: .opacity)

    /// The same while only a number changes, so a new activity pops in but a new volume just slides.
    private var kind: Int {
        switch activity {
        case .none: return 0
        case .face: return 1
        case .music: return 2
        case .timer: return 3
        case .timerDone: return 4
        case .event: return 5
        case .charging: return 6
        case .lowBattery: return 7
        case .volume: return 8
        case .brightness: return 9
        case .headphones: return 10
        case .songTitle: return 11
        case .download: return 12
        case .notice: return 13
        case .says: return 14
        case .task: return 15
        }
    }

    @ViewBuilder private var leading: some View {
        switch activity {
        case .none: EmptyView()
        case .face: FaceView(face: face, size: 18)
        case .music: ArtworkView(image: music.artwork, radius: 5).frame(width: 22, height: 22)
        case .charging: if showsFace { FaceView(face: face, size: 18) } else { Image(systemName: "bolt.fill") }
        case .timer: if let countdown { TimerRing(countdown: countdown) }
        case .timerDone: Image(systemName: "bell.fill").modifier(Ringing())
        case .event: Image(systemName: "calendar").modifier(Ringing())
        case .lowBattery: if showsFace { FaceView(face: face, size: 18) } else { Image(systemName: "battery.25") }
        case let .volume(level, muted): Image(systemName: Self.speaker(level, muted))
        case let .brightness(level): Image(systemName: "sun.max.fill").rotationEffect(.degrees(level * 90)).scaleEffect(0.85 + level * 0.25)
        case .headphones: Image(systemName: "headphones").modifier(Ringing())
        case .songTitle: ArtworkView(image: music.artwork, radius: 5).frame(width: 22, height: 22)
        case .download: Image(systemName: "arrow.down.circle.fill")
        case let .notice(symbol, _): Image(systemName: symbol).modifier(Ringing())
        case .task: Image(systemName: "hammer.fill")
        case .says: if showsFace { FaceView(face: face, size: 18) } else { Image(systemName: "sparkles").modifier(Ringing()) }
        }
    }

    @ViewBuilder private var trailing: some View {
        switch activity {
        case .none: EmptyView()
        case .face: if face.mood == .asleep { SnoreView(power: face.power) }
        case .music:
            // Boop dances in place of the bars.
            if showsFace { FaceView(face: face, size: 18, tint: music.tint) } else { EqualizerView(tint: music.tint, power: face.power) }
        case let .charging(percent, detail):
            HStack(spacing: 7) {
                BatteryGauge(percent: percent, color: .green)
                if let detail { Text(detail).font(.system(size: 11, weight: .medium)).monospacedDigit().lineLimit(1) }
            }
            .padding(.horizontal, 6)
        case .timer: if let countdown { CountdownLabel(countdown: countdown) }
        case .timerDone: Text("Done")
        case .event:
            if let event {
                TimelineView(.periodic(from: .now, by: 5)) { timeline in
                    Text((event.countdown(at: timeline.date) ?? "Soon").replacingOccurrences(of: "in ", with: ""))
                }
            }
        case let .lowBattery(percent): BatteryGauge(percent: percent, color: .red)
        case let .volume(level, muted): bar(muted ? 0 : level)
        case let .brightness(level): bar(level)
        case let .headphones(name): words(name)
        case let .songTitle(title): words(title)
        case let .download(_, size): words(size).monospacedDigit()
        case let .notice(_, text), let .says(text): words(text)
        case let .task(name, start):
            TimelineView(.periodic(from: start, by: 1)) { timeline in
                Text(LiveTask.label(from: start, to: timeline.date)).font(.system(size: 11, weight: .medium)).monospacedDigit()
            }
            .accessibilityLabel("\(name) is running")
        }
    }

    private func words(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .medium)).lineLimit(1).padding(.horizontal, 8)
    }

    private func bar(_ level: Double) -> some View {
        Capsule().fill(.white.opacity(0.25))
            .overlay(alignment: .leading) { Capsule().fill(.white).frame(width: 60 * level) }
            .frame(width: 60, height: 5)
            .clipShape(Capsule())
    }

    private static func speaker(_ level: Double, _ muted: Bool) -> String {
        if muted || level == 0 { return "speaker.slash.fill" }
        return level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }
}

/// Empties as the time runs out. A step a second can't be told from a glide at this size, and costs next to nothing.
private struct TimerRing: View {
    @Environment(\.accent) private var accent
    let countdown: Countdown

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let isClosing = !countdown.isPaused && countdown.remaining(at: timeline.date) <= 10
            let isBeat = isClosing && Int(countdown.remaining(at: timeline.date).rounded(.up)) % 2 == 0
            ZStack {
                Circle().stroke(.white.opacity(0.22), lineWidth: 2.5)
                Circle().trim(from: 0, to: countdown.fraction(at: timeline.date))
                    .stroke(isClosing ? accent : .white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if countdown.isPaused { Image(systemName: "pause.fill").font(.system(size: 6)) }
            }
            .frame(width: 15, height: 15)
            .scaleEffect(isBeat ? 1.18 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isBeat)
        }
    }
}

/// A battery that fills up to its level when it appears, with the number inside.
private struct BatteryGauge: View {
    let percent: Int
    let color: Color
    @State private var isFilled = false
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        HStack(spacing: 1.5) {
            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(color.opacity(0.28))
                .overlay(alignment: .leading) {
                    Rectangle().fill(color.opacity(0.85)).frame(width: isFilled || isStill ? 32 * CGFloat(percent) / 100 : 0)
                }
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay { Text("\(percent)").font(.system(size: 11, weight: .bold)).monospacedDigit() }
                .frame(width: 32, height: 16)
            Capsule().fill(color.opacity(0.5)).frame(width: 2, height: 6)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.25)) { isFilled = true } }
        .accessibilityElement()
        .accessibilityLabel("\(percent) percent")
    }
}

/// Swings to a stop, like something that was just tapped.
private struct Ringing: ViewModifier {
    @State private var angle = 24.0
    @Environment(\.accessibilityReduceMotion) private var isStill

    func body(content: Content) -> some View {
        content.rotationEffect(.degrees(isStill ? 0 : angle), anchor: .top)
            .onAppear { withAnimation(.interpolatingSpring(mass: 1, stiffness: 260, damping: 5).delay(0.15)) { angle = 0 } }
    }
}

/// Decorative bars; they don't analyze the sound. 30 frames a second is smooth at this size and easy on the battery.
private struct EqualizerView: View {
    let tint: Color
    let power: PowerBudget

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / Double(max(power.small, 1)), paused: power.small == 0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                for bar in 0..<4 {
                    let offset = Double(bar)
                    // Two waves that never line up, so the movement doesn't look like a loop.
                    let wave = sin(time * (4.1 + offset * 0.7) + offset * 2.1) + sin(time * (6.3 - offset * 0.5) + offset)
                    let height = 9 + 2.75 * wave
                    let rect = CGRect(x: offset * 4.5, y: (size.height - height) / 2, width: 2.5, height: height)
                    context.fill(Path(roundedRect: rect, cornerRadius: 1.25), with: .color(tint))
                }
            }
        }
        .frame(width: 16, height: 16)
    }
}

// MARK: Expanded

private struct ExpandedView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var music: MusicMonitor
    @ObservedObject var clipboard: ClipboardMonitor
    @Namespace var tabs

    static let margin: CGFloat = 20

    @State private var width: CGFloat = 0

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 1) { // either side of the camera
                let pages = model.pages.visible.compactMap(Page.init)
                ForEach(pages.prefix(5), id: \.self) { tab($0) }
                Spacer()
                ForEach(pages.dropFirst(5), id: \.self) { tab($0) }
                Button { model.openSettings?() } label: {
                    Image(systemName: "gearshape").frame(width: 23, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(.secondary).help("Settings").accessibilityLabel("Settings")
                if let battery = model.battery, !Settings.isMinimal {
                    // The smallest size has no room for the symbol beside the camera.
                    let isTight = Settings.size == .compact
                    Label("\(battery.percent)%", systemImage: battery.isPluggedIn ? "bolt.fill" : "battery.75")
                        .foregroundStyle(battery.isPluggedIn ? Color.green : Color.secondary)
                        .monospacedDigit()
                        .labelStyle(TightLabelStyle(showsSymbol: !isTight))
                        .padding(.leading, 4)
                }
            }
            .font(.system(size: 11, weight: .medium))
            .frame(height: model.geometry.notch.height)

            GeometryReader { proxy in
                // Side by side, sliding under the notch's outline. The gap keeps neighbors out of sight.
                let step = proxy.size.width + Self.margin * 2
                HStack(spacing: Self.margin * 2) {
                    ForEach(model.pages.visible.compactMap(Page.init), id: \.self) { page in
                        content(of: page)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .opacity(page == model.page ? 1 : 0)
                            .allowsHitTesting(page == model.page)
                            .accessibilityHidden(page != model.page)
                    }
                }
                .offset(x: -step * CGFloat(model.pages.visible.firstIndex(of: model.page.rawValue) ?? 0))
            }
            if let event = model.event, !model.isMirrorOn { EventRow(event: event) }
        }
        .padding(.horizontal, Self.margin)
        .padding(.bottom, 16)
        .overlay { if model.isDropTarget { DropHint(top: model.geometry.notch.height, isOverAirDrop: model.isOverAirDrop) } }
        .foregroundStyle(.white)
        .contentShape(Rectangle())
        .background(GeometryReader { space in
            Color.clear.onAppear { width = space.size.width }.onChange(of: space.size.width) { width = $0 }
        })
        .onDrop(of: [.fileURL], delegate: FileDrop(model: model, width: width))
    }
}

/// Takes files: on the left to hold on to them, on the right to send them straight away.
private struct FileDrop: DropDelegate {
    let model: NotchModel
    let width: CGFloat

    func dropEntered(info: DropInfo) {
        look(at: info)
        model.isDropTarget = true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        look(at: info)
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) { model.isDropTarget = false }

    func performDrop(info: DropInfo) -> Bool {
        let providers = info.itemProviders(for: [.fileURL]), isForAirDrop = model.isOverAirDrop
        model.isDropTarget = false
        // What is being dragged can be read right away. Providers may take a while, or never answer.
        let urls = NSPasteboard(name: .drag).readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if !urls.isEmpty {
            model.take(urls, forAirDrop: isForAirDrop)
            return true
        }
        guard !providers.isEmpty else { return false }
        Task { @MainActor in
            var files: [URL] = []
            for provider in providers {
                let file = await withCheckedContinuation { done in _ = provider.loadObject(ofClass: URL.self) { url, _ in done.resume(returning: url) } }
                if let file, file.isFileURL { files.append(file) }
            }
            model.take(files, forAirDrop: isForAirDrop)
        }
        return true
    }

    private func look(at info: DropInfo) {
        let isOver = info.location.x > width * (1 - DropHint.airDropShare)
        if model.isOverAirDrop != isOver { model.isOverAirDrop = isOver }
    }
}

private struct DropHint: View {
    static let airDropShare = 0.36
    let top: CGFloat
    let isOverAirDrop: Bool

    var body: some View {
        GeometryReader { space in
            HStack(spacing: 8) {
                zone("Drop to hold on to it", "tray.and.arrow.down.fill", isChosen: !isOverAirDrop)
                zone("AirDrop", "dot.radiowaves.left.and.right", isChosen: isOverAirDrop).frame(width: space.size.width * Self.airDropShare)
            }
        }
        .background(Color.black.padding(-8)) // or the page shows through
        .padding(EdgeInsets(top: top + 6, leading: 14, bottom: 14, trailing: 14))
        .allowsHitTesting(false)
    }

    private func zone(_ title: String, _ symbol: String, isChosen: Bool) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 20))
            Text(title).font(.system(size: 13, weight: .semibold))
        }
        .opacity(isChosen ? 1 : 0.55)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(white: isChosen ? 0.24 : 0.1))
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(isChosen ? 0.8 : 0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
        }
    }
}

private extension ExpandedView {
    @ViewBuilder func content(of page: Page) -> some View {
        switch page {
        case .music: PlayerView(music: music, sound: model.volumeMonitor, isVisible: model.isExpanded && model.page == .music)
        case .timer: TimerView(time: model.time, isVisible: model.isExpanded && model.page == .timer)
        case .clips: ClipsView(clipboard: clipboard, turnOn: { model.setKeepsClips(true) }, ask: model.ask(about:), note: model.addToNote)
        case .today: TodayView(calendar: model.calendar, isVisible: model.isExpanded && model.page == .today, askForEvents: model.askForEvents, askForTasks: model.askForTasks)
        case .tools: ToolsView(model: model, tools: model.tools, isVisible: model.isExpanded && model.page == .tools)
        case .notes: NotesView(notes: model.notes)
        case .chat: ChatView(chat: model.chat)
        case .boop: BoopPage(face: model.face, time: model.time, isVisible: model.isExpanded && model.page == .boop)
        }
    }

    func icon(_ symbol: String) -> some View {
        Image(systemName: symbol).frame(width: 26, height: 22).contentShape(Rectangle())
    }

    func tab(_ page: Page) -> some View {
        let isSelected = model.page == page
        return Button { model.page = page } label: {
            icon(page.symbol).background {
                if isSelected {
                    GlassPane(shape: Capsule()).matchedGeometryEffect(id: "selected", in: tabs)
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? Color.white : Color.secondary)
        .help(page.title)
        .accessibilityLabel(page.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The symbol right beside its text, where every point counts.
private struct TightLabelStyle: LabelStyle {
    var showsSymbol = true

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 2) {
            if showsSymbol { configuration.icon }
            configuration.title
        }
    }
}

private struct EventRow: View {
    let event: UpcomingEvent

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                Text(event.title).foregroundStyle(.white).lineLimit(1)
                Spacer(minLength: 8)
                JoinButton(event: event, now: timeline.date)
                Text(event.countdown(at: timeline.date) ?? event.start.formatted(date: .omitted, time: .shortened))
                    .monospacedDigit()
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .frame(height: 22)
    }
}
