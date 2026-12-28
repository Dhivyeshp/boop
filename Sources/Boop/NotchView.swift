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
    static let open = Animation.spring(response: 0.42, dampingFraction: 0.8)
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

    var body: some View {
        let expanded = model.openSize
        let shape = NotchShape(size: model.isExpanded ? expanded : model.geometry.closedSize(for: model.activity),
                               flare: model.isExpanded ? 12 : 5, radius: model.isExpanded ? 26 : 10)
        ZStack(alignment: .top) {
            Backdrop(shape: shape, music: model.music, page: model.page, size: expanded, isVisible: model.isExpanded)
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
                ClosedView(activity: model.activity, notch: model.geometry.notch, countdown: model.countdown, event: model.event, music: model.music, face: model.face, showsFace: model.showsFace)
                    .compositingGroup()
                    .transition(Motion.closed)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipShape(shape)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .symbolRenderingMode(.monochrome) // icons take exactly the color they are given
        .animation(model.isExpanded ? Motion.open : Motion.close, value: model.isExpanded)
        .animation(Motion.activity, value: model.activity)
        .animation(Motion.activity, value: model.event == nil)
        .animation(.spring(response: 0.36, dampingFraction: 0.86), value: model.page)
    }
}

/// Dark glass with a soft light in one corner, in the cover's color for music. It is solid black at the top, and all over
/// while closed, so it can't be told apart from the real notch.
private struct Backdrop: View {
    let shape: NotchShape
    @ObservedObject var music: MusicMonitor
    let page: Page
    let size: CGSize
    let isVisible: Bool
    @Environment(\.accessibilityReduceTransparency) private var isOpaque

    private var tint: Color {
        switch page {
        case .music: return music.tint.opacity(music.artwork == nil ? 0.06 : 0.2)
        case .timer, .clips, .notes, .chat, .boop: return .white.opacity(0.07)
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            if !isOpaque {
                BehindWindowBlur().frame(width: size.width, height: size.height)
                LinearGradient(stops: [.init(color: .black, location: 0.16), .init(color: .black.opacity(0.56), location: 0.5),
                                       .init(color: .black.opacity(0.34), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: size.width + 32, height: size.height)
            }
            // Clears as the notch opens and is back before it has closed. The outline comes from the clip
            // around everything, so this fade can keep its own time without the edges drifting apart.
            Color.black
                .opacity(isVisible && !isOpaque ? 0 : 1)
                .animation(.easeOut(duration: isVisible ? 0.35 : 0.14), value: isVisible)
            Group {
                RadialGradient(colors: [tint, .clear],
                               center: UnitPoint(x: 0.18, y: 1.1), startRadius: 0, endRadius: size.width * 0.7)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: .black, location: 0.6)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: size.width, height: size.height)
                    .animation(.easeInOut(duration: 0.5), value: tint)
                shape.stroke(LinearGradient(stops: [.init(color: .clear, location: 0.1), .init(color: .white.opacity(0.18), location: 0.4),
                                                    .init(color: .white.opacity(0.5), location: 0.8)],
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
    let countdown: Countdown?
    let event: UpcomingEvent?
    @ObservedObject var music: MusicMonitor
    @ObservedObject var face: FaceModel
    let showsFace: Bool

    var body: some View {
        HStack(spacing: 0) {
            // In a stack, a side keeps its width even with nothing in it.
            ZStack { leading.id(kind).transition(Self.pop) }.frame(width: activity.wingWidth)
            Color.clear.frame(width: notch.width) // the camera
            ZStack { trailing.id(kind).transition(Self.pop) }.frame(width: activity.wingWidth)
        }
        .frame(height: notch.height)
        .font(.system(size: 12, weight: .semibold))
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
        }
    }

    @ViewBuilder private var trailing: some View {
        switch activity {
        case .none: EmptyView()
        case .face: if face.mood == .asleep { SnoreView(power: face.power) }
        case .music:
            // Boop dances in place of the bars.
            if showsFace { FaceView(face: face, size: 18, color: music.tint) } else { EqualizerView(tint: music.tint, power: face.power) }
        case let .charging(percent): BatteryGauge(percent: percent, color: .green)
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
        case let .headphones(name): Text(name).font(.system(size: 11, weight: .medium)).lineLimit(1).padding(.horizontal, 8)
        }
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
    let countdown: Countdown

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let isClosing = !countdown.isPaused && countdown.remaining(at: timeline.date) <= 10
            let isBeat = isClosing && Int(countdown.remaining(at: timeline.date).rounded(.up)) % 2 == 0
            ZStack {
                Circle().stroke(.white.opacity(0.22), lineWidth: 2.5)
                Circle().trim(from: 0, to: countdown.fraction(at: timeline.date))
                    .stroke(isClosing ? Color.orange : .white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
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

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 2) { // either side of the camera
                tab(.music, "music.note", "Now playing")
                tab(.timer, "timer", "Timer")
                tab(.clips, "doc.on.clipboard", "Copied")
                tab(.notes, "note.text", "Notes")
                tab(.chat, "bubble.left", "Ask Claude")
                tab(.boop, "face.smiling", "Boop")
                Spacer()
                if model.page == .clips && !clipboard.history.clips.isEmpty {
                    Button(action: clipboard.clear) { icon("trash") }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Clear")
                        .accessibilityLabel("Clear")
                }
                if let battery = model.battery {
                    Label("\(battery.percent)%", systemImage: battery.isPluggedIn ? "bolt.fill" : "battery.75")
                        .foregroundStyle(battery.isPluggedIn ? Color.green : Color.secondary)
                        .monospacedDigit()
                }
            }
            .font(.system(size: 11, weight: .medium))
            .frame(height: model.geometry.notch.height)

            GeometryReader { proxy in
                // Side by side, sliding under the notch's outline. The gap keeps neighbors out of sight.
                let step = proxy.size.width + Self.margin * 2
                HStack(spacing: Self.margin * 2) {
                    ForEach(Page.allCases, id: \.self) { page in
                        content(of: page)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .opacity(page == model.page ? 1 : 0)
                            .allowsHitTesting(page == model.page)
                            .accessibilityHidden(page != model.page)
                    }
                }
                .offset(x: -step * CGFloat(model.page.rawValue))
            }
            if let event = model.event { EventRow(event: event) }
        }
        .padding(.horizontal, Self.margin)
        .padding(.bottom, 16)
        .overlay { if model.isDropTarget { DropHint(top: model.geometry.notch.height) } }
        .foregroundStyle(.white)
        .contentShape(Rectangle())
        .onDrop(of: [.fileURL], isTargeted: $model.isDropTarget) { providers in
            for provider in providers {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url, url.isFileURL else { return }
                    Task { @MainActor in model.clipboard.add(file: url) }
                }
            }
            model.page = .clips
            return true
        }
    }
}

private struct DropHint: View {
    let top: CGFloat

    var body: some View {
        Label("Drop to keep here", systemImage: "arrow.down.doc.fill")
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(white: 0.12).opacity(0.94))
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
            }
            .padding(EdgeInsets(top: top + 6, leading: 14, bottom: 14, trailing: 14))
            .allowsHitTesting(false)
    }
}

private extension ExpandedView {
    @ViewBuilder func content(of page: Page) -> some View {
        switch page {
        case .music: PlayerView(music: music, isVisible: model.isExpanded && model.page == .music)
        case .timer: TimerView(model: model)
        case .clips: ClipsView(clipboard: clipboard) { model.setKeepsClips(true) }
        case .notes: NotesView(notes: model.notes)
        case .chat: ChatView(chat: model.chat)
        case .boop: BoopPage(face: model.face, isVisible: model.isExpanded && model.page == .boop)
        }
    }

    func icon(_ symbol: String) -> some View {
        Image(systemName: symbol).frame(width: 26, height: 22).contentShape(Rectangle())
    }

    func tab(_ page: Page, _ symbol: String, _ label: String) -> some View {
        let isSelected = model.page == page
        return Button { model.page = page } label: {
            icon(symbol).background {
                if isSelected {
                    GlassPane(shape: Capsule()).matchedGeometryEffect(id: "selected", in: tabs)
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? Color.white : Color.secondary)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
                Text(event.countdown(at: timeline.date) ?? event.start.formatted(date: .omitted, time: .shortened))
                    .monospacedDigit()
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .frame(height: 22)
    }
}

private struct ArtworkView: View {
    let image: NSImage?
    let radius: CGFloat

    var body: some View {
        // The picture is an overlay so that a wide cover is cropped instead of pushing its neighbors.
        Color.white.opacity(0.12).overlay {
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "music.note").foregroundStyle(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

private struct PlayerView: View {
    @ObservedObject var music: MusicMonitor
    let isVisible: Bool

    var body: some View {
        if let song = music.song {
            HStack(spacing: 14) {
                ArtworkView(image: music.artwork, radius: 12)
                    .frame(width: 88, height: 88)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.12)))
                    // The cover sinks back a little while paused.
                    .scaleEffect(song.isPlaying ? 1 : 0.92)
                    .opacity(song.isPlaying ? 1 : 0.7)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: song.isPlaying)
                VStack(alignment: .leading, spacing: 4) {
                    Text(song.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(song.artist).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    ProgressBar(song: song, tint: music.tint, isVisible: isVisible) { music.seek(to: $0) }.id(song.trackID)
                    HStack(spacing: 14) {
                        button("backward.fill", "Previous", music.previous).buttonStyle(RoundButtonStyle())
                        button(song.isPlaying ? "pause.fill" : "play.fill", "Play or pause", music.playPause)
                            .buttonStyle(RoundButtonStyle(size: 34, isProminent: true))
                        button("forward.fill", "Next", music.next).buttonStyle(RoundButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "music.note").font(.system(size: 22))
                Text("Play something in Music or Spotify").font(.system(size: 11)).multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
        }
        .accessibilityLabel(label)
    }
}

private struct ProgressBar: View {
    let song: NowPlaying
    let tint: Color
    let isVisible: Bool
    let seek: (TimeInterval) -> Void
    @State private var dragged: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let elapsed = dragged.map { $0 * song.duration } ?? song.elapsed(at: timeline.date)
            let fraction = song.duration > 0 ? elapsed / song.duration : 0
            HStack(spacing: 6) {
                Text(NowPlaying.clock(elapsed))
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule().fill(tint).frame(width: proxy.size.width * fraction)
                            // Glides between the once-a-second updates, but only while someone can see it.
                            .animation(dragged == nil && isVisible ? .linear(duration: 1) : nil, value: fraction)
                    }
                    .frame(height: 4)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { dragged = min(max($0.location.x / proxy.size.width, 0), 1) }
                        .onEnded { _ in
                            if let dragged, song.duration > 0 { seek(dragged * song.duration) }
                            dragged = nil
                        })
                }
                .frame(height: 14)
                Text(NowPlaying.clock(song.duration))
            }
            .font(.system(size: 9, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}
