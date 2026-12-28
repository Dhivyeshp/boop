import BoopCore
import SwiftUI

/// The song, its buttons, and where it is heard.
struct PlayerView: View {
    @ObservedObject var music: MusicMonitor
    @ObservedObject var sound: VolumeMonitor
    let isVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var isStill

    /// The old song leaves the way the new one is going.
    private static func slide(from edge: Edge) -> AnyTransition {
        let side: CGFloat = edge == .trailing ? 36 : -36
        return .asymmetric(insertion: .offset(x: side).combined(with: .opacity), removal: .offset(x: -side).combined(with: .opacity))
    }

    var body: some View {
        if let song = music.song {
            HStack(spacing: 14) {
                cover(song)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(song.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                            ArtistOrWords(song: song, lyrics: music.lyrics, tint: music.tint, isVisible: isVisible)
                        }
                        .id(song.trackID)
                        .transition(isStill ? .opacity : Self.slide(from: music.cameFrom))
                        Spacer(minLength: 0)
                        if let isFavorite = song.isFavorite {
                            toggle(isFavorite ? "star.fill" : "star", isFavorite ? "Remove from favorites" : "Add to favorites",
                                   isOn: isFavorite, action: music.toggleFavorite)
                        }
                    }
                    .animation(.spring(response: 0.38, dampingFraction: 0.85), value: song.trackID)
                    ProgressBar(song: song, tint: music.tint, isVisible: isVisible) { music.seek(to: $0) }.id(song.trackID)
                    HStack(spacing: 8) {
                        controls(song)
                        Spacer(minLength: 8)
                        VolumeSlider(sound: sound)
                        OutputMenu(sound: sound)
                    }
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

    private func cover(_ song: NowPlaying) -> some View {
        Button(action: music.openPlayer) {
            ArtworkView(image: music.artwork, radius: 12)
                .frame(width: 88, height: 88)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .help("Open \(song.player.rawValue)")
        .accessibilityLabel("Open \(song.player.rawValue)")
        // The cover sinks back a little while paused.
        .scaleEffect(song.isPlaying ? 1 : 0.92)
        .opacity(song.isPlaying ? 1 : 0.7)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: song.isPlaying)
    }

    @ViewBuilder private func controls(_ song: NowPlaying) -> some View {
        if let isShuffling = song.isShuffling {
            toggle("shuffle", isShuffling ? "Shuffle is on" : "Shuffle is off", isOn: isShuffling, action: music.toggleShuffle)
        }
        button("backward.fill", "Previous", music.previous).buttonStyle(RoundButtonStyle())
        button(song.isPlaying ? "pause.fill" : "play.fill", "Play or pause", music.playPause)
            .buttonStyle(RoundButtonStyle(size: 34, isProminent: true))
        button("forward.fill", "Next", music.next).buttonStyle(RoundButtonStyle())
        if let mode = song.repeatMode {
            toggle(mode == .one ? "repeat.1" : "repeat",
                   mode == .off ? "Repeat is off" : mode == .one ? "Repeating this song" : "Repeating everything",
                   isOn: mode != .off, action: music.nextRepeatMode)
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
        }
        .accessibilityLabel(label)
    }

    /// Lit in the cover's color while on, with a dot below so that it doesn't rest on color alone.
    private func toggle(_ symbol: String, _ label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isOn ? music.tint : Color.secondary)
                .frame(width: 26, height: 26)
                .overlay(alignment: .bottom) { Circle().fill(music.tint).frame(width: 3, height: 3).opacity(isOn ? 1 : 0) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The artist, or the line being sung while there are words.
private struct ArtistOrWords: View {
    let song: NowPlaying
    let lyrics: Lyrics?
    let tint: Color
    let isVisible: Bool

    var body: some View {
        if let lyrics, isVisible, song.isPlaying {
            TimelineView(.periodic(from: .now, by: 0.4)) { timeline in
                let line = lyrics.line(at: song.elapsed(at: timeline.date) + 0.2)
                Text(line ?? song.artist).font(.system(size: 11, weight: line == nil ? .regular : .medium))
                    .foregroundStyle(line == nil ? Color.secondary : tint).lineLimit(1).minimumScaleFactor(0.85)
            }
        } else {
            Text(song.artist).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

private struct VolumeSlider: View {
    @ObservedObject var sound: VolumeMonitor

    var body: some View {
        if let level = sound.level {
            let shown = sound.isMuted ? 0 : level
            HStack(spacing: 6) {
                Button { _ = sound.toggleMute() } label: {
                    Image(systemName: sound.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 10)).frame(width: 18, height: 26).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(sound.isMuted ? "Unmute" : "Mute")
                .accessibilityLabel(sound.isMuted ? "Unmute" : "Mute")
                DragBar(fraction: shown, tint: .white) { sound.set(level: $0) }
                    .frame(width: 72, height: 26)
                    .accessibilityElement()
                    .accessibilityLabel("Volume")
                    .accessibilityValue("\(Int((shown * 100).rounded()))%")
                    .accessibilityAdjustableAction { sound.set(level: min(max(shown + ($0 == .increment ? 0.1 : -0.1), 0), 1)) }
            }
        }
    }
}

private struct OutputMenu: View {
    @ObservedObject var sound: VolumeMonitor

    var body: some View {
        if let output = sound.output {
            Menu {
                Picker("Play sound on", selection: Binding(get: { output.id }, set: { id in
                    if let chosen = sound.outputs.first(where: { $0.id == id }) { sound.choose(chosen) }
                })) {
                    ForEach(sound.outputs) { Label($0.name, systemImage: $0.symbol).tag($0.id) }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: output.symbol)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .frame(width: 28, height: 26)
            .help("Playing on \(output.name)")
            .accessibilityLabel("Sound output: \(output.name)")
        }
    }
}

/// A thin bar to drag anywhere along its length.
private struct DragBar: View {
    let fraction: Double
    let tint: Color
    var animation: Animation?
    let onDrag: (Double) -> Void
    var onEnd: () -> Void = {}

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                Capsule().fill(tint).frame(width: proxy.size.width * min(max(fraction, 0), 1)).animation(animation, value: fraction)
            }
            .frame(height: 4)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { onDrag(min(max($0.location.x / proxy.size.width, 0), 1)) }
                .onEnded { _ in onEnd() })
        }
    }
}

private struct ProgressBar: View {
    let song: NowPlaying
    let tint: Color
    let isVisible: Bool
    let seek: (TimeInterval) -> Void
    @State private var dragged: Double?
    /// False just after coming into view, when the bar has to be in the right place at once instead of gliding there.
    @State private var isGliding = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let elapsed = dragged.map { $0 * song.duration } ?? song.elapsed(at: timeline.date)
            HStack(spacing: 6) {
                Text(NowPlaying.clock(elapsed))
                // Glides between the once-a-second updates, but only while someone can see it.
                DragBar(fraction: song.duration > 0 ? elapsed / song.duration : 0, tint: tint,
                        animation: dragged == nil && isVisible && isGliding ? .linear(duration: 1) : nil) {
                    dragged = $0
                } onEnd: {
                    if let dragged, song.duration > 0 { seek(dragged * song.duration) }
                    dragged = nil
                }
                .frame(height: 14)
                Text(NowPlaying.clock(song.duration))
            }
            .font(.system(size: 9, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityElement()
            .accessibilityLabel("Position in the song")
            .accessibilityValue("\(NowPlaying.clock(elapsed)) of \(NowPlaying.clock(song.duration))")
            .accessibilityAdjustableAction { seek(min(max(elapsed + ($0 == .increment ? 10 : -10), 0), max(song.duration - 1, 0))) }
        }
        .task(id: isVisible) {
            isGliding = false
            guard isVisible, (try? await Task.sleep(nanoseconds: 1_200_000_000)) != nil else { return }
            isGliding = true
        }
    }
}

struct ArtworkView: View {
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
