import AppKit
import ServiceManagement

/// Opening Boop when the Mac starts.
enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) throws {
        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }
}

/// A page of Privacy & Security in System Settings.
enum SystemPane: String {
    case calendars = "Privacy_Calendars", reminders = "Privacy_Reminders", camera = "Privacy_Camera", accessibility = "Privacy_Accessibility"

    func open() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(rawValue)") else { return }
        NSWorkspace.shared.open(url)
    }
}
