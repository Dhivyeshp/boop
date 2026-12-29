import AppKit
import BoopCore

@main
struct BoopApp {
    @MainActor private static let delegate = AppDelegate()

    @MainActor static func main() {
        #if DEBUG
        if let flag = CommandLine.arguments.firstIndex(of: "--snapshots"), CommandLine.arguments.count > flag + 1 {
            Snapshots.pretendVoiceOverIsOn()
            Snapshots.write(to: URL(fileURLWithPath: CommandLine.arguments[flag + 1]))
            exit(Snapshots.reportControls() ? 0 : 1)
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--compare"), CommandLine.arguments.count > flag + 2 {
            Snapshots.compare(URL(fileURLWithPath: CommandLine.arguments[flag + 1]), with: URL(fileURLWithPath: CommandLine.arguments[flag + 2]))
            return
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--hooks"), CommandLine.arguments.count > flag + 1 {
            Snapshots.tryHooks(CommandLine.arguments[flag + 1] == "on")
            return
        }
        if CommandLine.arguments.contains("--try-update") { Snapshots.tryUpdate() }
        if let flag = CommandLine.arguments.firstIndex(of: "--demo"), CommandLine.arguments.count > flag + 1 {
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            Snapshots.demo(page: Page(rawValue: CommandLine.arguments[flag + 1]) ?? .music)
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

    private let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(update), keyEquivalent: "")

    /// Links such as boop://show?text=Hello, from other apps and scripts.
    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach { controller?.model.follow($0) }
        urls.compactMap(AssistantNews.init).suffix(1).forEach { controller?.model.show($0) }
        urls.compactMap(OutsideNotice.init).prefix(1).forEach { controller?.model.show($0) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller = NotchController()
        controller?.model.openSettings = { [weak self] in self?.showSettings() }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled",
                                     accessibilityDescription: "Boop")
        let menu = NSMenu()
        menu.delegate = self
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        let tour = NSMenuItem(title: "Welcome Tour", action: #selector(showWelcome), keyEquivalent: "")
        for item in [awakeItem, .separator(), settingsItem, tour, updateItem] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(NSMenuItem(title: "Quit Boop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
        #if DEBUG
        if ProcessInfo.processInfo.environment["BOOP_DRAG"] != nil, let model = controller?.model {
            welcome.show { close in WelcomeView(model: model, step: .give, finish: close) }
            Snapshots.tryDrag(model)
            return
        }
        #endif
        if !Settings.hasSeenWelcome { showWelcome() }
        if CommandLine.arguments.contains("--update"), let updater = controller?.model.updater {
            Task {
                await updater.check()
                updater.install()
            }
        }
    }

    /// Opening Boop while it is running, from Applications or Spotlight. There is no Dock icon, so show something to click on.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if Settings.hasSeenWelcome { showSettings() } else { showWelcome() }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.model.notes.save()
        controller?.model.clipboard.save()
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
        updateItem.title = controller?.model.updater.release.map { "Update to Boop \($0.version)…" } ?? "Check for Updates…"
        awakeItem.state = controller?.model.keepAwake.isOn == true ? .on : .off
    }

    @objc private func update() {
        guard let updater = controller?.model.updater else { return }
        Task {
            if updater.release == nil { await updater.check() }
            let alert = NSAlert()
            if let release = updater.release {
                alert.messageText = "Boop \(release.version) is out"
                alert.informativeText = "You have \(Updater.current). Boop closes for a moment and opens again as the new version. "
                    + "If volume and brightness stop showing in the notch afterwards, remove Boop from the Accessibility list in Privacy & Security and add it again."
                alert.addButton(withTitle: "Update")
                alert.addButton(withTitle: "What's New")
                alert.addButton(withTitle: "Later")
                NSApp.activate(ignoringOtherApps: true)
                switch alert.runModal() {
                case .alertFirstButtonReturn: updater.install()
                case .alertSecondButtonReturn: NSWorkspace.shared.open(release.page)
                default: break
                }
            } else {
                if case let .failed(why) = updater.state { alert.messageText = why } else { alert.messageText = "You have the latest Boop, \(Updater.current)" }
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
            }
        }
    }

    @objc private func toggleAwake() {
        guard let awake = controller?.model.keepAwake else { return }
        awake.set(!awake.isOn)
    }
}
