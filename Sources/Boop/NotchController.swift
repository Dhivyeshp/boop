import AppKit
import BoopCore
import Combine
import SwiftUI

/// A see-through window over the notch that never takes focus from the app in use.
final class NotchPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        ignoresMouseEvents = true
    }

    /// Whether typing goes here after a click. Only the chat needs that; elsewhere a click must leave the keyboard alone.
    var takesKeyboard = false {
        didSet {
            guard oldValue, !takesKeyboard, isKeyWindow else { return }
            // There is no way to hand the keyboard back except to leave the screen for a moment.
            orderOut(nil)
            orderFrontRegardless()
        }
    }

    override var canBecomeKey: Bool { takesKeyboard }

    /// These normally come from the Edit menu, which an app without a menu bar doesn't have.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock) == .command,
           let action = ["x": #selector(NSText.cut(_:)), "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
                         "a": #selector(NSText.selectAll(_:))][event.charactersIgnoringModifiers?.lowercased()],
           firstResponder?.tryToPerform(action, with: nil) == true { return true }
        return super.performKeyEquivalent(with: event)
    }

    // AppKit otherwise pushes windows down below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Buttons react to the first click even though the panel isn't focused.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Places the panel and opens or closes it as the pointer comes and goes.
///
/// While closed the window ignores the mouse, so clicks reach the menu bar and
/// a global monitor sees the pointer. While open, a slow timer checks for it leaving.
@MainActor
final class NotchController {
    private static let hoverDelay: TimeInterval = 0.08

    private let panel = NotchPanel()
    let model: NotchModel
    private var monitor: Any?
    private var scrollMonitor: Any?
    private var keyMonitor: Any?
    private var pageWatcher: AnyCancellable?
    private var swipe = PageSwipe()
    private let dragBoard = NSPasteboard(name: .drag)
    private var dragCountAtPress = 0
    private var isDraggingFiles = false
    private var leaveTimer: Timer?
    /// The open notch as it was when the pointer was last on it. A page that is less tall doesn't close it.
    private var hoveredSize = CGSize.zero
    private var pendingOpen: Task<Void, Never>?

    init() {
        model = NotchModel(geometry: Self.currentGeometry())
        let view = FirstMouseHostingView(rootView: NotchView(model: model))
        view.sizingOptions = []
        panel.contentView = view
        place()
        panel.orderFrontRegardless()
        model.start()

        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .leftMouseDragged]) { [weak self] event in
            let type = event.type
            Task { @MainActor in self?.pointerChanged(type) }
        }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            // Local monitors run on the main thread.
            MainActor.assumeIsolated { self?.scrolled(event) }
            return event
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let isHandled = MainActor.assumeIsolated { () -> Bool in
                guard let self, event.keyCode == 53, event.window === self.panel, self.model.isExpanded else { return false } // Escape
                self.close()
                return true
            }
            return isHandled ? nil : event
        }
        // A published value is announced before it is set, so act a moment later.
        pageWatcher = model.$page.dropFirst().removeDuplicates().sink { [weak self] _ in
            Task { @MainActor in self?.pageTurned() }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: panel, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.model.chat.focus() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.place() }
        }
    }

    /// The built-in display if it has a notch, otherwise the primary screen.
    private static func currentGeometry() -> NotchGeometry {
        let screens = NSScreen.screens
        guard let screen = screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? screens.first else {
            return NotchGeometry(screen: .zero, topInset: 0, leftWidth: nil, rightWidth: nil)
        }
        return NotchGeometry(screen: screen.frame, topInset: screen.safeAreaInsets.top,
                             leftWidth: screen.auxiliaryTopLeftArea?.width,
                             rightWidth: screen.auxiliaryTopRightArea?.width)
    }

    private func place() {
        model.geometry = Self.currentGeometry()
        panel.setFrame(model.geometry.frame(for: NotchGeometry.windowSize), display: true)
    }

    private var isOverClosed: Bool {
        model.geometry.isOverClosed(NSEvent.mouseLocation, activity: model.activity, margin: isDraggingFiles ? 20 : 0)
    }

    private func pointerChanged(_ type: NSEvent.EventType) {
        switch type {
        case .leftMouseDown:
            dragCountAtPress = dragBoard.changeCount
            isDraggingFiles = false
        case .leftMouseDragged:
            // The drag pasteboard changes only when something is picked up, so moving
            // a window or selecting text past the notch doesn't open it.
            guard dragBoard.changeCount != dragCountAtPress,
                  dragBoard.types?.contains(.fileURL) == true else { return }
            isDraggingFiles = true
            pointerMoved()
        default:
            isDraggingFiles = false
            pointerMoved()
        }
    }

    private func pointerMoved() {
        guard !model.isExpanded else { return }
        lookAtPointer()
        guard isOverClosed else {
            pendingOpen?.cancel()
            pendingOpen = nil
            return
        }
        guard pendingOpen == nil else { return }
        // A short wait, so passing over the notch doesn't open it.
        pendingOpen = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.hoverDelay * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.pendingOpen = nil
            if self.isOverClosed { self.open() }
        }
    }

    /// Lets Boop follow the pointer. Closed, the face is left of the camera; open, it is in the middle.
    private func lookAtPointer() {
        let shape = model.geometry.frame(for: model.isExpanded ? model.openSize
                                                                : model.geometry.closedSize(for: model.activity))
        let eyes = CGPoint(x: model.isExpanded ? shape.midX : shape.minX + 19, y: shape.midY)
        model.face.look(at: NSEvent.mouseLocation, from: eyes)
    }

    // MARK: Turning pages

    private func scrolled(_ event: NSEvent) {
        guard model.isExpanded, event.window === panel else { return }
        let step: Int
        if event.phase.isEmpty && event.momentumPhase.isEmpty {
            if isOverLongText(event) { return } // there the wheel is for reading
            // Shift turns a wheel sideways, which scrolls the strip of copied things.
            step = event.scrollingDeltaX == 0 ? swipe.wheel(delta: event.scrollingDeltaY, now: Date()) : 0
        } else {
            guard event.momentumPhase.isEmpty else { return } // coasting after the fingers left
            step = swipe.track(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, phase: phase(of: event),
                               listCanScroll: event.scrollingDeltaX != 0 && listCanScroll(under: event))
        }
        if step != 0, model.turnPage(by: step) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    private func phase(of event: NSEvent) -> PageSwipe.Phase {
        if event.phase.contains(.began) { return .began }
        return event.phase.contains(.ended) || event.phase.contains(.cancelled) ? .ended : .changed
    }

    /// Whether a list under the pointer still has room to move this way. At its end, the swipe turns the page.
    private func listCanScroll(under event: NSEvent) -> Bool {
        guard let content = panel.contentView, let hit = content.hitTest(event.locationInWindow),
              let list = (hit as? NSScrollView) ?? hit.enclosingScrollView, let document = list.documentView else { return false }
        let visible = list.documentVisibleRect
        return event.scrollingDeltaX < 0 ? visible.maxX < document.frame.maxX - 1 : visible.minX > document.frame.minX + 1
    }

    private func isOverLongText(_ event: NSEvent) -> Bool {
        guard let hit = panel.contentView?.hitTest(event.locationInWindow),
              let list = (hit as? NSScrollView) ?? hit.enclosingScrollView, let document = list.documentView else { return false }
        return document.frame.height > list.documentVisibleRect.height + 1
    }

    // MARK: Opening and closing

    /// Going to the chat is a wish to type. Opening the notch by accident while it shows the chat is not,
    /// so then it takes a click.
    private func pageTurned() {
        panel.takesKeyboard = model.isExpanded && model.page == .chat
        if panel.takesKeyboard { panel.makeKey() }
    }

    private func open() {
        if isDraggingFiles { model.page = .clips }
        model.isExpanded = true
        hoveredSize = model.openSize
        panel.ignoresMouseEvents = false
        panel.takesKeyboard = model.page == .chat
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        leaveTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.closeIfPointerLeft() }
        }
    }

    private func closeIfPointerLeft() {
        lookAtPointer()
        let pointer = NSEvent.mouseLocation
        if model.geometry.isOverOpen(pointer, size: model.openSize) { hoveredSize = model.openSize }
        // Stay open while a button is held: the progress bar may be mid-drag.
        // While typing, only Escape or a click elsewhere closes it.
        guard model.isExpanded, !panel.isKeyWindow, NSEvent.pressedMouseButtons == 0,
              !model.geometry.isOverOpen(pointer, size: hoveredSize) else { return }
        close()
    }

    private func close() {
        leaveTimer?.invalidate()
        leaveTimer = nil
        panel.ignoresMouseEvents = true
        panel.takesKeyboard = false
        model.isExpanded = false
    }
}
