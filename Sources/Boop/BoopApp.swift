import AppKit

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
            Snapshots.demo(page: ["timer": .timer, "clips": .clips, "chat": .chat, "notes": .notes, "boop": .boop][CommandLine.arguments[flag + 1]] ?? .music)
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
    private let welcome = GlassWindow(title: "Welcome to Boop", size: GlassWindow.tourSize)
    private var statusItem: NSStatusItem?
    private let settings = GlassWindow(title: "Boop Settings", size: GlassWindow.settingsSize)
    private let awakeItem = NSMenuItem(title: "Keep the Mac Awake", action: #selector(toggleAwake), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller = NotchController()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled",
                                     accessibilityDescription: "Boop")
        let menu = NSMenu()
        menu.delegate = self
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        let tour = NSMenuItem(title: "Welcome Tour", action: #selector(showWelcome), keyEquivalent: "")
        for item in [awakeItem, .separator(), settingsItem, tour] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(NSMenuItem(title: "Quit Boop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
        if !Settings.hasSeenWelcome { showWelcome() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.model.notes.save()
    }

    @objc private func showWelcome() {
        guard let model = controller?.model else { return }
        welcome.show(onClose: model.finishWelcome) { close in WelcomeView(model: model, finish: close) }
    }

    @objc private func showSettings() {
        guard let model = controller?.model else { return }
        settings.show { _ in SettingsView(model: model) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        awakeItem.state = controller?.model.keepAwake.isOn == true ? .on : .off
    }

    @objc private func toggleAwake() {
        guard let awake = controller?.model.keepAwake else { return }
        awake.set(!awake.isOn)
    }
}
