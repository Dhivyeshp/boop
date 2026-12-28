import BoopCore
import SwiftUI

/// Flat against the top of the screen, flared where it meets the edge, round at the bottom.
struct NotchShape: Shape {
    var flare: CGFloat
    var radius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(flare, radius) }
        set { (flare, radius) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let flare = min(self.flare, rect.height / 2)
        let radius = min(self.radius, rect.height - flare)
        let left = rect.minX, right = rect.maxX, top = rect.minY, bottom = rect.maxY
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

struct NotchView: View {
    @ObservedObject var model: NotchModel

    private var size: CGSize {
        guard model.isExpanded else { return model.geometry.closedSize(for: model.activity) }
        // Room for the flares and the bounce inside the window.
        let full = NotchGeometry.expandedSize
        return CGSize(width: full.width - 32, height: full.height - (model.event == nil ? 42 : 12))
    }

    var body: some View {
        let shape = NotchShape(flare: model.isExpanded ? 12 : 5, radius: model.isExpanded ? 26 : 10)
        ZStack(alignment: .top) {
            shape.fill(.black)
            if model.isExpanded {
                ExpandedView(model: model, music: model.music, clipboard: model.clipboard)
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top)))
            } else {
                ClosedView(activity: model.activity, notch: model.geometry.notch, music: model.music)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .animation(.spring(response: 0.38, dampingFraction: 0.76), value: model.isExpanded)
        .animation(.spring(response: 0.38, dampingFraction: 0.8), value: model.activity)
    }
}

// MARK: Closed

private struct ClosedView: View {
    let activity: Activity
    let notch: CGSize
    @ObservedObject var music: MusicMonitor

    var body: some View {
        HStack(spacing: 0) {
            leading.frame(width: activity.wingWidth)
            Color.clear.frame(width: notch.width) // the camera
            trailing.frame(width: activity.wingWidth)
        }
        .frame(height: notch.height)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white)
    }

    @ViewBuilder private var leading: some View {
        switch activity {
        case .none: EmptyView()
        case .music: ArtworkView(image: music.artwork, radius: 5).frame(width: 22, height: 22)
        case .charging: Image(systemName: "bolt.fill").foregroundStyle(.green)
        case let .volume(level, muted): Image(systemName: Self.speaker(level, muted))
        case .brightness: Image(systemName: "sun.max.fill")
        case .headphones: Image(systemName: "headphones")
        }
    }

    @ViewBuilder private var trailing: some View {
        switch activity {
        case .none: EmptyView()
        case .music: EqualizerView()
        case let .charging(percent): Text("\(percent)%").foregroundStyle(.green).monospacedDigit()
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

/// Decorative bars; they don't analyze the sound. A few steps a second keeps this cheap.
private struct EqualizerView: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.3)) { timeline in
            let step = timeline.date.timeIntervalSinceReferenceDate / 0.3
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { bar in
                    Capsule().fill(.white.opacity(0.85))
                        .frame(width: 2.5, height: 5 + 9 * abs(sin(step * 1.7 + Double(bar) * 2.1)))
                }
            }
            .frame(height: 16)
            .animation(.easeInOut(duration: 0.3), value: step)
        }
    }
}

// MARK: Expanded

private struct ExpandedView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var music: MusicMonitor
    @ObservedObject var clipboard: ClipboardMonitor

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) { // either side of the camera
                tab(.music, "music.note", "Now playing")
                tab(.clips, "doc.on.clipboard", "Copied")
                if model.page == .clips && !clipboard.history.clips.isEmpty {
                    Button(action: clipboard.clear) { icon("trash") }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Clear")
                        .accessibilityLabel("Clear")
                }
                Spacer()
                if let battery = model.battery {
                    Label("\(battery.percent)%", systemImage: battery.isPluggedIn ? "bolt.fill" : "battery.75")
                        .foregroundStyle(battery.isPluggedIn ? Color.green : Color.secondary)
                        .monospacedDigit()
                }
            }
            .font(.system(size: 11, weight: .medium))
            .frame(height: model.geometry.notch.height)

            Group {
                switch model.page {
                case .music: PlayerView(music: music)
                case .clips: ClipsView(clipboard: clipboard) { model.setKeepsClips(true) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let event = model.event { EventRow(event: event) }
        }
        .padding(.horizontal, 20)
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
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(white: 0.12))
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
            }
            .padding(EdgeInsets(top: top + 6, leading: 14, bottom: 14, trailing: 14))
            .allowsHitTesting(false)
    }
}

private extension ExpandedView {
    func icon(_ symbol: String) -> some View {
        Image(systemName: symbol).frame(width: 26, height: 22).contentShape(Rectangle())
    }

    func tab(_ page: Page, _ symbol: String, _ label: String) -> some View {
        let isSelected = model.page == page
        return Button { model.page = page } label: {
            icon(symbol).background(Capsule().fill(.white.opacity(isSelected ? 0.18 : 0)))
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
        ZStack {
            Color.white.opacity(0.12)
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

    var body: some View {
        if let song = music.song {
            HStack(spacing: 14) {
                ArtworkView(image: music.artwork, radius: 12)
                    .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(song.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(song.artist).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    ProgressBar(song: song) { music.seek(to: $0) }
                    HStack(spacing: 18) {
                        button("backward.fill", "Previous", music.previous)
                        button(song.isPlaying ? "pause.fill" : "play.fill", "Play or pause", music.playPause)
                        button("forward.fill", "Next", music.next)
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
            Image(systemName: symbol).font(.system(size: 15)).frame(width: 26, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct ProgressBar: View {
    let song: NowPlaying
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
                        Capsule().fill(.white).frame(width: proxy.size.width * fraction)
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
