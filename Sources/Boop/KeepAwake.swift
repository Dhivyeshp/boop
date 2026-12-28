import Foundation

/// Keeps the screen on while it is turned on. It ends with Boop, or when the battery runs low.
@MainActor
final class KeepAwake: ObservableObject {
    @Published private(set) var isOn = false
    private var activity: NSObjectProtocol?

    func set(_ on: Bool) {
        guard on != isOn else { return }
        isOn = on
        if on {
            activity = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled],
                                                             reason: "Keep the Mac awake")
        } else if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }
}
