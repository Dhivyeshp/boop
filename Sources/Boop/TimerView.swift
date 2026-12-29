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

/// Timers, focus sessions, a stopwatch and clocks, one at a time.
struct TimerView: View {
    @ObservedObject var time: TimeModel
    let isVisible: Bool

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                ForEach(TimeModel.Mode.allCases, id: \.self) { mode in
                    let isSelected = mode == time.mode
                    Button { time.mode = mode } label: {
                        Label(mode.title, systemImage: mode.symbol)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8).frame(height: 23)
                            .background { if isSelected { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.white.opacity(0.14)) } }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .frame(width: 98)
            Group {
                switch time.mode {
                case .timer: TimersView(time: time)
                case .focus: FocusView(time: time)
                case .stopwatch: StopwatchView(time: time, isVisible: isVisible)
                case .clocks: ClocksView(time: time)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private func timeButton(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
    Button(action: action) { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)) }
        .help(label).accessibilityLabel(label)
}

private struct CountdownRing: View {
    @Environment(\.accent) private var accent
    let countdown: Countdown
    var size: CGFloat = 56

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            ZStack {
                Circle().stroke(.white.opacity(0.12), lineWidth: size / 10)
                Circle().trim(from: 0, to: countdown.fraction(at: timeline.date))
                    .stroke(accent, style: StrokeStyle(lineWidth: size / 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: Timers

private struct TimersView: View {
    @Environment(\.accent) private var accent
    @ObservedObject var time: TimeModel
    @State private var isAdding = false

    var body: some View {
        let timers = time.timers
        if timers.isEmpty || isAdding {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ForEach(time.presets.minutes, id: \.self) { minutes in
                        Button { start(minutes) } label: {
                            VStack(spacing: 0) {
                                Text("\(minutes)").font(.system(size: 18, weight: .semibold, design: .rounded))
                                Text("min").font(.system(size: 9, weight: .medium)).opacity(0.6)
                            }
                        }
                        .buttonStyle(PresetStyle())
                        .accessibilityLabel("Start a \(minutes) minute timer")
                    }
                }
                dial(canCancel: !timers.isEmpty)
            }
        } else if timers.count == 1, let item = timers.first {
            HStack(spacing: 14) {
                CountdownRing(countdown: item.countdown)
                CountdownLabel(countdown: item.countdown)
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .opacity(item.countdown.isPaused ? 0.5 : 1)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    timeButton("plus", "Another timer") { isAdding = true }.buttonStyle(RoundButtonStyle())
                    Button { time.addMinute(item.id) } label: { Text("+1").font(.system(size: 12, weight: .semibold)) }
                        .buttonStyle(RoundButtonStyle()).help("Add a minute").accessibilityLabel("Add a minute")
                    timeButton(item.countdown.isPaused ? "play.fill" : "pause.fill", item.countdown.isPaused ? "Resume" : "Pause") { time.toggle(item.id) }
                        .buttonStyle(RoundButtonStyle(size: 36, isProminent: true))
                    timeButton("xmark", "Stop") { time.stop(item.id) }.buttonStyle(RoundButtonStyle())
                }
            }
        } else {
            HStack(spacing: 8) {
                ForEach(timers) { item in tile(item) }
                if !time.shelf.isFull { timeButton("plus", "Another timer") { isAdding = true }.buttonStyle(RoundButtonStyle()) }
            }
        }
    }

    private func start(_ minutes: Int) {
        time.start(minutes: minutes)
        isAdding = false
    }

    /// Any length: down and up in steps, start, and keep it as a preset.
    private func dial(canCancel: Bool) -> some View {
        let isSaved = time.presets.contains(time.length), hasRoom = time.presets.minutes.count < TimerPresets.limit
        return HStack(spacing: 6) {
            timeButton("minus", "Shorter") { time.stepLength(up: false) }.buttonStyle(RoundButtonStyle(size: 26))
            Text("\(time.length) min").font(.system(size: 13, weight: .semibold)).monospacedDigit().frame(width: 62)
                .rolling(Double(time.length))
            timeButton("plus", "Longer") { time.stepLength(up: true) }.buttonStyle(RoundButtonStyle(size: 26))
            timeButton("play.fill", "Start") { start(time.length) }.buttonStyle(RoundButtonStyle(size: 28, isProminent: true)).padding(.leading, 4)
            timeButton(isSaved ? "star.fill" : "star", isSaved ? "Forget this length" : hasRoom ? "Keep this length" : "There is room for \(TimerPresets.limit)", time.togglePreset)
                .buttonStyle(RoundButtonStyle(size: 26)).disabled(!isSaved && !hasRoom).opacity(!isSaved && !hasRoom ? 0.4 : 1)
            if canCancel { timeButton("xmark", "Back") { isAdding = false }.buttonStyle(RoundButtonStyle(size: 26)) }
        }
    }

    private func tile(_ item: TimerShelf.Item) -> some View {
        VStack(spacing: 6) {
            CountdownLabel(countdown: item.countdown).font(.system(size: 17, weight: .semibold, design: .rounded))
                .opacity(item.countdown.isPaused ? 0.5 : 1)
            HStack(spacing: 4) {
                timeButton(item.countdown.isPaused ? "play.fill" : "pause.fill", item.countdown.isPaused ? "Resume" : "Pause") { time.toggle(item.id) }
                timeButton("xmark", "Stop") { time.stop(item.id) }
            }
            .buttonStyle(RoundButtonStyle(size: 24))
        }
        .frame(maxWidth: .infinity).frame(height: 76)
        .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), tint: accent, strength: 0.9))
    }
}

private struct PresetStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Preset(configuration: configuration) }

    private struct Preset: View {
        @Environment(\.accent) private var accent
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(GlassPane(shape: RoundedRectangle(cornerRadius: 13, style: .continuous),
                                      tint: accent, strength: isHovered ? 2 : 1.2))
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

// MARK: Focus

private struct FocusView: View {
    @Environment(\.accent) private var accent
    @ObservedObject var time: TimeModel

    /// How far Boop has come, and what is next.
    private var progress: String {
        let log = time.log, next = log.toEarn.first.flatMap { extra in log.missing(for: extra).map { "\(extra.title): \($0)" } }
        return [log.summary(at: Date()), next].compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        if let session = time.focus, let countdown = time.focusCountdown {
            HStack(spacing: 14) {
                CountdownRing(countdown: countdown)
                VStack(alignment: .leading, spacing: 2) {
                    CountdownLabel(countdown: countdown).font(.system(size: 28, weight: .semibold, design: .rounded))
                        .opacity(countdown.isPaused ? 0.5 : 1)
                    Text(session.title).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        ForEach(1...session.plan.rounds, id: \.self) { round in
                            Circle().fill(round < session.round || (round == session.round && session.phase != .work) ? accent : .white.opacity(0.2))
                                .frame(width: 6, height: 6)
                        }
                    }
                    .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    timeButton(countdown.isPaused ? "play.fill" : "pause.fill", countdown.isPaused ? "Resume" : "Pause", time.toggleFocus)
                        .buttonStyle(RoundButtonStyle(size: 36, isProminent: true))
                    timeButton("forward.end.fill", session.phase == .work ? "Take the break now" : "Skip the break", time.skipPhase).buttonStyle(RoundButtonStyle())
                    timeButton("xmark", "End the session", time.endFocus).buttonStyle(RoundButtonStyle())
                }
            }
        } else {
            let plan = Settings.focusPlan
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(plan.rounds) rounds of \(plan.work) minutes").font(.system(size: 15, weight: .semibold))
                    Text("\(plan.rest) minutes off after each, \(plan.longRest) at the end.\nChange the lengths in the settings.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    Text(progress).font(.system(size: 11, weight: .medium)).foregroundStyle(accent).monospacedDigit()
                }
                Spacer(minLength: 0)
                timeButton("play.fill", "Start focusing", time.startFocus).buttonStyle(RoundButtonStyle(size: 42, isProminent: true))
            }
        }
    }
}

// MARK: Stopwatch

private struct StopwatchView: View {
    @ObservedObject var time: TimeModel
    let isVisible: Bool

    var body: some View {
        let watch = time.watch
        HStack(spacing: 14) {
            TimelineView(.animation(minimumInterval: 0.1, paused: !watch.isRunning || !isVisible)) { _ in
                Text(Stopwatch.label(watch.elapsed(at: Date()))).font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit()
                    .accessibilityLabel("Stopwatch").accessibilityValue(NowPlaying.clock(watch.elapsed(at: Date())))
            }
            Spacer(minLength: 0)
            if !watch.laps.isEmpty {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .trailing, spacing: 3) {
                        ForEach(Array(watch.laps.enumerated().reversed()), id: \.offset) { index, lap in
                            Text("\(index + 1)   \(Stopwatch.label(lap))").monospacedDigit()
                        }
                    }
                }
                .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: true, vertical: false)
            }
            HStack(spacing: 6) {
                if watch.isRunning {
                    timeButton("flag.fill", "Lap", time.lap).buttonStyle(RoundButtonStyle())
                } else if !watch.isFresh {
                    timeButton("arrow.counterclockwise", "Start over", time.resetWatch).buttonStyle(RoundButtonStyle())
                }
                timeButton(watch.isRunning ? "pause.fill" : "play.fill", watch.isRunning ? "Stop" : "Start", time.toggleWatch)
                    .buttonStyle(RoundButtonStyle(size: 38, isProminent: true))
            }
        }
    }
}

// MARK: Clocks

private struct ClocksView: View {
    @ObservedObject var time: TimeModel

    var body: some View {
        if time.clocks.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "globe").font(.system(size: 20))
                Text("Choose cities in the settings").font(.system(size: 11))
            }
            .foregroundStyle(.secondary)
        } else {
            TimelineView(.everyMinute) { timeline in
                HStack(spacing: 8) {
                    ForEach(time.clocks) { clock in
                        VStack(spacing: 3) {
                            Text(clock.city).font(.system(size: 11, weight: .medium)).lineLimit(1)
                            Text(Self.format(clock.zone).string(from: timeline.date)).font(.system(size: 18, weight: .semibold, design: .rounded))
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(clock.difference(from: .current, at: timeline.date)).font(.system(size: 9)).foregroundStyle(.secondary)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity).frame(height: 74)
                        .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), strength: 0.7))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private static func format(_ zone: TimeZone) -> DateFormatter {
        let format = DateFormatter()
        format.dateStyle = .none
        format.timeStyle = .short
        format.timeZone = zone
        return format
    }
}
