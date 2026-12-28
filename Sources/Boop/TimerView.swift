import BoopCore
import SwiftUI

/// The time left, updated once a second.
struct CountdownLabel: View {
    let countdown: Countdown

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            Text(countdown.label(at: timeline.date)).monospacedDigit()
        }
    }
}

struct TimerView: View {
    @ObservedObject var model: NotchModel

    var body: some View {
        if let countdown = model.countdown {
            HStack(spacing: 20) {
                ring(countdown)
                CountdownLabel(countdown: countdown)
                    .font(.system(size: 38, weight: .semibold, design: .rounded))
                    .opacity(countdown.isPaused ? 0.5 : 1)
                Spacer()
                HStack(spacing: 8) {
                    button("+1", "Add a minute", model.addMinute).buttonStyle(RoundButtonStyle(size: 34))
                    button(symbol: countdown.isPaused ? "play.fill" : "pause.fill", countdown.isPaused ? "Resume" : "Pause", model.toggleTimer)
                        .buttonStyle(RoundButtonStyle(size: 38, isProminent: true))
                    button(symbol: "xmark", "Stop", model.stopTimer).buttonStyle(RoundButtonStyle(size: 34))
                }
            }
        } else {
            HStack(spacing: 10) {
                ForEach([5, 15, 25, 45], id: \.self) { minutes in
                    Button { model.startTimer(minutes: minutes) } label: {
                        VStack(spacing: 0) {
                            Text("\(minutes)").font(.system(size: 24, weight: .semibold, design: .rounded))
                            Text("min").font(.system(size: 10, weight: .medium)).opacity(0.6)
                        }
                    }
                    .buttonStyle(PresetStyle())
                    .accessibilityLabel("Start a \(minutes) minute timer")
                }
            }
        }
    }

    private func ring(_ countdown: Countdown) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            ZStack {
                Circle().stroke(.white.opacity(0.12), lineWidth: 6)
                Circle().trim(from: 0, to: countdown.fraction(at: timeline.date))
                    .stroke(.orange, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: 58, height: 58)
    }

    private func button(_ title: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.system(size: 13, weight: .semibold)) }
            .help(label).accessibilityLabel(label)
    }

    private func button(symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 14, weight: .semibold)) }
            .help(label).accessibilityLabel(label)
    }
}

private struct PresetStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Preset(configuration: configuration)
    }

    private struct Preset: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .frame(maxWidth: .infinity)
                .frame(height: 72)
                .background(GlassPane(shape: RoundedRectangle(cornerRadius: 16, style: .continuous),
                                      tint: .orange, strength: isHovered ? 2 : 1.2))
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}
