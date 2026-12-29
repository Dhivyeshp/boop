import AppKit
import SwiftUI

/// One of Boop's own windows, such as the welcome tour: dark glass, with nothing in the title bar.
@MainActor
final class GlassWindow: NSObject, NSWindowDelegate {
    static let tourSize = CGSize(width: 480, height: 590)
    static let settingsSize = CGSize(width: 640, height: 560)

    private let title: String
    private let size: CGSize
    private var window: NSWindow?
    private var onClose: (() -> Void)?

    init(title: String, size: CGSize) {
        self.title = title
        self.size = size
    }

    /// `content` gets a way to close the window. `onClose` runs once, whichever way it was closed.
    func show<Content: View>(onClose: @escaping () -> Void = {}, @ViewBuilder content: (@escaping () -> Void) -> Content) {
        if window == nil {
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = title
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.appearance = NSAppearance(named: .darkAqua)
            let view = NSHostingView(rootView: content { [weak window] in window?.close() })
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
