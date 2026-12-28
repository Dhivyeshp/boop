import AppKit
import SwiftUI

/// Shows the welcome tour in a window of its own.
@MainActor
final class WelcomeWindow: NSObject, NSWindowDelegate {
    static let size = CGSize(width: 480, height: 540)

    private var window: NSWindow?
    private var onClose: (() -> Void)?

    /// `onClose` runs once, whether the tour was finished or closed halfway.
    func show(for model: NotchModel, onClose: @escaping () -> Void = {}) {
        if window == nil {
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: Self.size), styleMask: [.titled, .closable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = "Welcome to Boop"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.appearance = NSAppearance(named: .darkAqua)
            let view = NSHostingView(rootView: WelcomeView(model: model) { [weak window] in window?.close() })
            view.sizingOptions = [] // or it makes the window taller by the hidden title bar
            window.contentView = view
            window.delegate = self
            window.center()
            self.window = window
            self.onClose = onClose
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        onClose?()
        onClose = nil
    }
}
