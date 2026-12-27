import AppKit
import BoopCore

/// Everything the notch shows. Views read it; monitors feed it.
@MainActor
final class NotchModel: ObservableObject {
    @Published var geometry: NotchGeometry
    @Published var isExpanded = false
    @Published private(set) var activity: Activity = .none
    @Published private(set) var battery: BatteryState?

    let music = MusicMonitor()
    private let batteryMonitor = BatteryMonitor()
    private let volumeMonitor = VolumeMonitor()
    private var arbiter = ActivityArbiter()

    init(geometry: NotchGeometry) {
        self.geometry = geometry
        music.onChange = { [weak self] song in
            self?.arbiter.isMusicPlaying = song?.isPlaying ?? false
            self?.refreshActivity()
        }
        batteryMonitor.onChange = { [weak self] state in
            guard let self else { return }
            let justPluggedIn = self.battery.map { !$0.isPluggedIn && state.isPluggedIn } ?? false
            self.battery = state
            if justPluggedIn { self.flash(.charging(percent: state.percent), for: 3) }
        }
        volumeMonitor.onChange = { [weak self] level, muted in
            self?.flash(.volume(level: level, muted: muted), for: 1.5)
        }
        music.start()
        batteryMonitor.start()
        volumeMonitor.start()
    }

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
}
