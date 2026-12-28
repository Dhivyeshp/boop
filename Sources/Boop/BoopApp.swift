import AppKit
import ServiceManagement

@main
struct BoopApp {
    @MainActor private static let delegate = AppDelegate()

    @MainActor static func main() {
        #if DEBUG
        if let flag = CommandLine.arguments.firstIndex(of: "--snapshots"), CommandLine.arguments.count > flag + 1 {
            _ = NSApplication.shared
            Snapshots.write(to: URL(fileURLWithPath: CommandLine.arguments[flag + 1]))
            return
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--demo"), CommandLine.arguments.count > flag + 1 {
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            Snapshots.demo(page: ["timer": .timer, "clips": .clips, "chat": .chat, "boop": .boop][CommandLine.arguments[flag + 1]] ?? .music)
            return
        }
        #endif
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var controller: NotchController?
    private var statusItem: NSStatusItem?
    private let popUpsItem = NSMenuItem(title: "Replace Volume and Brightness Pop-ups", action: #selector(togglePopUps), keyEquivalent: "")
    private let faceItem = NSMenuItem(title: "Show Boop's Face", action: #selector(toggleFace), keyEquivalent: "")
    private let clipsItem = NSMenuItem(title: "Keep What I Copy", action: #selector(toggleClips), keyEquivalent: "")
    private let eventItem = NSMenuItem(title: "Show Next Calendar Event", action: #selector(toggleEvent), keyEquivalent: "")
    private let keyItem = NSMenuItem(title: "Remove Claude Key…", action: #selector(removeKey), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller = NotchController()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled",
                                     accessibilityDescription: "Boop")
        let menu = NSMenu()
        menu.delegate = self
        for item in [faceItem, clipsItem, popUpsItem, eventItem, keyItem, loginItem] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Boop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        popUpsItem.state = !Settings.replacesPopUps ? .off : AXIsProcessTrusted() ? .on : .mixed
        faceItem.state = Settings.showsFace ? .on : .off
        clipsItem.state = Settings.keepsClips ? .on : .off
        eventItem.state = Settings.showsNextEvent ? .on : .off
        keyItem.isHidden = controller?.model.chat.hasKey != true
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func togglePopUps() {
        // A dash in the menu means it is waiting for Accessibility: ask again instead of turning it off.
        controller?.model.setReplacesPopUps(popUpsItem.state != .on)
    }

    @objc private func toggleFace() {
        controller?.model.setShowsFace(!Settings.showsFace)
    }

    @objc private func toggleClips() {
        controller?.model.setKeepsClips(!Settings.keepsClips)
    }

    @objc private func toggleEvent() {
        Task {
            guard let model = controller?.model, await !model.setShowsNextEvent(!Settings.showsNextEvent) else { return }
            let alert = NSAlert()
            alert.messageText = "Boop can't read your calendar"
            alert.informativeText = "Allow it in System Settings, Privacy & Security, Calendars, then try again."
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func removeKey() {
        let alert = NSAlert()
        alert.messageText = "Remove your Claude API key?"
        alert.informativeText = "It is deleted from this Mac's Keychain, and the current chat is cleared. The key itself keeps working until you delete it in the Claude Console."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { controller?.model.chat.removeKey() }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
