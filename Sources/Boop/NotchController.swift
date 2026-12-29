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
        canHide = false
    }

    /// Whether typing goes here after a click. Only pages to type on need that; elsewhere a click must leave the keyboard alone.
    var takesKeyboard = false {
        didSet {
            guard oldValue, !takesKeyboard, isKeyWindow else { return }
            // Just opened, or after its settings were closed, Boop is the app in use itself. Then it steps aside for the one before it.
            if NSWorkspace.shared.frontmostApplication == .current, !NSApp.windows.contains(where: { $0.isVisible && $0.styleMask.contains(.titled) }) {
                NSApp.hide(nil) // the notch itself stays
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.unhideWithoutActivation() }
                return
            }
            // The keyboard only goes back to the app in use when the window that has it leaves the screen.
            // An invisible one takes it and leaves, so that the notch itself never blinks.
            handBack.setFrameOrigin(frame.origin)
            handBack.makeKeyAndOrderFront(nil)
            handBack.orderOut(nil)
        }
    }

    private lazy var handBack = HandBackPanel()

    private final class HandBackPanel: NSPanel {
        init() {
            super.init(contentRect: CGRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            isOpaque = false
            backgroundColor = .clear
            alphaValue = 0
            hasShadow = false
            hidesOnDeactivate = false
            isReleasedWhenClosed = false
            ignoresMouseEvents = true
            animationBehavior = .none
            level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
            collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        }

        override var canBecomeKey: Bool { true }
    }

    override var canBecomeKey: Bool { takesKeyboard }

    /// These normally come from the Edit menu, which an app without a menu bar doesn't have.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock) == .command,
           let action = ["x": #selector(NSText.cut(_:)), "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
                         "a": #selector(NSText.selectAll(_:)), "z": Selector(("undo:"))][event.charactersIgnoringModifiers?.lowercased()],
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
    /// Swiping on the closed notch needs a moment before it opens.
    private static var hoverDelay: TimeInterval { max(Settings.hoverDelay, Settings.swipesSongs ? 0.4 : 0) }

    private let panel = NotchPanel()
    let model: NotchModel
    private var monitor: Any?
    private var scrollMonitor: Any?
    private var closedScrollMonitor: Any?
    private var keyMonitor: Any?
    private var searchWatcher: AnyCancellable?
    private var pageWatcher: AnyCancellable?
    private var tourWatcher: AnyCancellable?
    private var tourTimer: Timer?
    private var swipe = PageSwipe()
    private let dragBoard = NSPasteboard(name: .drag)
    private var dragCountAtPress = 0
    private var returning: Task<Void, Never>?
    private var isDraggingFiles = false {
        didSet {
            guard isDraggingFiles != oldValue else { return }
            returning?.cancel()
            returning = nil
            guard !isDraggingFiles else { return OwnSpace.release(panel) }
            // The button is up before the files arrive, and a window that moves in between never gets them.
            returning = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled else { return }
                OwnSpace.hold(self.panel)
            }
        }
    }
    private var leaveTimer: Timer?
    private var pendingOpen: Task<Void, Never>?

    init() {
        model = NotchModel(geometry: Self.currentGeometry())
        let view = FirstMouseHostingView(rootView: NotchView(model: model))
        view.sizingOptions = []
        panel.contentView = view
        place()
        panel.orderFrontRegardless()
        OwnSpace.hold(panel)
        model.start()

        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            let type = event.type
            Task { @MainActor in self?.pointerChanged(type) }
        }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            // Local monitors run on the main thread.
            MainActor.assumeIsolated { self?.scrolled(event) }
            return event
        }
        closedScrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            MainActor.assumeIsolated { self?.scrolledClosed(event) }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let isHandled = MainActor.assumeIsolated { () -> Bool in
                guard let self, event.window === self.panel, self.model.isExpanded else { return false }
                if self.model.page == .notes, event.charactersIgnoringModifiers == "n",
                   event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command {
                    self.model.notes.add()
                    return true
                }
                guard event.keyCode == 53 else { return false } // Escape
                self.close()
                return true
            }
            return isHandled ? nil : event
        }
        model.chat.onAsk = { [weak self] in self?.close() }
        model.notes.onSwitch = { [weak self] in self?.panel.undoManager?.removeAllActions() }
        // A published value is announced before it is set, so act a moment later.
        pageWatcher = model.$page.dropFirst().removeDuplicates().sink { [weak self] _ in
            Task { @MainActor in self?.pageTurned() }
        }
        searchWatcher = model.clipboard.$isSearching.dropFirst().removeDuplicates().sink { [weak self] _ in
            Task { @MainActor in self?.pageTurned() }
        }
        tourWatcher = model.$awaitsFile.removeDuplicates().sink { [weak self] waits in
            MainActor.assumeIsolated { self?.watchOwnDrags(waits) }
        }
        model.onSettings = { [weak self] in self?.place() }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: panel, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.focusText() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.place() }
        }
    }

    /// The chosen screen; by itself the one with a notch, otherwise the primary one.
    private static func currentGeometry() -> NotchGeometry {
        let screens = NSScreen.screens
        let chosen: NSScreen?
        switch Settings.display {
        case .automatic: chosen = screens.first { $0.safeAreaInsets.top > 0 }
        case .main: chosen = screens.first
        case .pointer: chosen = screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(NSEvent.mouseLocation) }
        }
        guard let screen = chosen ?? screens.first else {
            return NotchGeometry(screen: .zero, topInset: 0, leftWidth: nil, rightWidth: nil)
        }
        return NotchGeometry(screen: screen.frame, topInset: screen.safeAreaInsets.top,
                             leftWidth: screen.auxiliaryTopLeftArea?.width,
                             rightWidth: screen.auxiliaryTopRightArea?.width)
    }

    private func place() {
        var geometry = Self.currentGeometry()
        geometry.centersFace = Settings.centersFace
        model.geometry = geometry
        panel.setFrame(model.geometry.frame(for: NotchGeometry.windowSize), display: true)
    }

    private var isOverClosed: Bool {
        model.geometry.isOverClosed(NSEvent.mouseLocation, activity: model.activity, margin: isDraggingFiles ? 20 : 0)
    }

    private func pointerChanged(_ type: NSEvent.EventType) {
        switch type {
        case .leftMouseUp:
            isDraggingFiles = false
            model.face.setOffered(false)
        case .leftMouseDown:
            dragCountAtPress = dragBoard.changeCount
            isDraggingFiles = false
            // The mirror stays until its cross or a click in another app. The question about the camera is no such click.
            if model.isMirrorOn { close() }
        case .leftMouseDragged:
            // The drag pasteboard changes only when something is picked up, so moving
            // a window or selecting text past the notch doesn't open it.
            guard dragBoard.changeCount != dragCountAtPress,
                  dragBoard.types?.contains(.fileURL) == true else { return }
            isDraggingFiles = true
            let shape = model.geometry.frame(for: model.geometry.notch), pointer = NSEvent.mouseLocation
            model.face.setOffered(model.isExpanded || hypot(pointer.x - shape.midX, pointer.y - shape.midY) < 380)
            pointerMoved()
        default:
            isDraggingFiles = false
            pointerMoved()
        }
    }

    /// Drags from Boop's own windows, as in the tour, don't reach the monitor, which only hears of other apps.
    private func watchOwnDrags(_ on: Bool) {
        tourTimer?.invalidate()
        tourTimer = nil
        guard on else { return }
        let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if NSEvent.pressedMouseButtons != 0 {
                    self.pointerChanged(.leftMouseDragged)
                } else if self.isDraggingFiles {
                    self.pointerChanged(.leftMouseUp)
                } else {
                    self.dragCountAtPress = self.dragBoard.changeCount
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common) // dragging keeps the usual mode waiting
        tourTimer = timer
    }

    private func pointerMoved() {
        guard !model.isExpanded else { return }
        if Settings.display == .pointer, !model.geometry.screen.insetBy(dx: -1, dy: -1).contains(NSEvent.mouseLocation) { place() }
        lookAtPointer()
        guard isOverClosed else {
            pendingOpen?.cancel()
            pendingOpen = nil
            return
        }
        guard pendingOpen == nil else { return }
        // A short wait, so passing over the notch doesn't open it.
        pendingOpen = Task { [weak self] in
            // Longer on the face below the camera, since a window's tabs may be right there.
            let isOnFace = self.map { $0.model.geometry.isOverChin(NSEvent.mouseLocation, activity: $0.model.activity) } ?? false
            try? await Task.sleep(nanoseconds: UInt64(max(Self.hoverDelay, isOnFace ? 0.35 : 0) * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.pendingOpen = nil
            if self.isOverClosed { self.open() }
        }
    }

    /// Lets Boop follow the pointer. Closed, the face is left of the camera; open, it is in the middle.
    private func lookAtPointer() {
        let shape = model.geometry.frame(for: model.isExpanded ? model.openSize
                                                                : model.geometry.closedSize(for: model.activity))
        let eyes = CGPoint(x: model.isExpanded || model.geometry.isFaceCentered(for: model.activity) ? shape.midX : shape.minX + 19, y: shape.midY)
        model.face.look(at: NSEvent.mouseLocation, from: eyes)
    }

    // MARK: Turning pages

    private func scrolled(_ event: NSEvent) {
        guard model.isExpanded, event.window === panel else { return }
        let step: Int
        if event.phase.isEmpty && event.momentumPhase.isEmpty {
            // Shift turns a wheel sideways, which scrolls the strip of copied things.
            step = event.scrollingDeltaX == 0 && !isOverTallText(event) ? swipe.wheel(delta: event.scrollingDeltaY, now: Date()) : 0
        } else {
            guard event.momentumPhase.isEmpty else { return } // coasting after the fingers left
            step = swipe.track(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, phase: phase(of: event),
                               listCanScroll: event.scrollingDeltaX != 0 && listCanScroll(under: event))
        }
        if step != 0, model.turnPage(by: step) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    /// A swipe across the closed notch skips songs, before it has had time to open.
    private func scrolledClosed(_ event: NSEvent) {
        guard Settings.swipesSongs, !model.isExpanded, isOverClosed, model.music.song != nil,
              event.momentumPhase.isEmpty, !event.phase.isEmpty else { return }
        pendingOpen?.cancel()
        pendingOpen = nil
        switch swipe.track(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, phase: phase(of: event)) {
        case 1: model.music.next()
        case -1: model.music.previous()
        default: return
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private func phase(of event: NSEvent) -> PageSwipe.Phase {
        if event.phase.contains(.began) { return .began }
        return event.phase.contains(.ended) || event.phase.contains(.cancelled) ? .ended : .changed
    }

    /// A wheel scrolls a long note or a long list of them, and turns pages everywhere else.
    private func isOverTallText(_ event: NSEvent) -> Bool {
        guard let hit = panel.contentView?.hitTest(event.locationInWindow),
              let list = (hit as? NSScrollView) ?? hit.enclosingScrollView, let document = list.documentView else { return false }
        return document.frame.height > list.documentVisibleRect.height + 1
    }

    /// Whether a list under the pointer still has room to move this way. At its end, the swipe turns the page.
    private func listCanScroll(under event: NSEvent) -> Bool {
        guard let content = panel.contentView, let hit = content.hitTest(event.locationInWindow),
              let list = (hit as? NSScrollView) ?? hit.enclosingScrollView, let document = list.documentView else { return false }
        let visible = list.documentVisibleRect
        return event.scrollingDeltaX < 0 ? visible.maxX < document.frame.maxX - 1 : visible.minX > document.frame.minX + 1
    }

    // MARK: Opening and closing

    /// Going to the chat or the notes is a wish to type. Opening the notch by accident while it shows them is not,
    /// so then it takes a click.
    private func pageTurned() {
        let hadKeyboard = panel.isKeyWindow
        if model.page != .clips { model.clipboard.isSearching = false }
        panel.takesKeyboard = model.isExpanded && wantsKeyboard
        guard panel.takesKeyboard else { return }
        panel.makeKey()
        if hadKeyboard { focusText() } // from one to the other, without the panel becoming key again
    }

    private var wantsKeyboard: Bool { model.page.takesKeyboard || (model.page == .clips && model.clipboard.isSearching) }

    private func focusText() {
        switch model.page {
        case .chat: model.chat.focus()
        case .notes: model.notes.focus()
        default: break
        }
    }

    private func open() {
        if isDraggingFiles { model.page = .clips }
        model.chat.lookForApp()
        model.isExpanded = true
        panel.ignoresMouseEvents = false
        panel.takesKeyboard = wantsKeyboard
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        leaveTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.closeIfPointerLeft() }
        }
    }

    private func closeIfPointerLeft() {
        lookAtPointer()
        // Stay open while a button is held: the progress bar may be mid-drag.
        // While typing, only Escape or a click elsewhere closes it.
        guard model.isExpanded, !model.staysOpen, !panel.isKeyWindow, NSEvent.pressedMouseButtons == 0,
              !model.geometry.isOverOpen(NSEvent.mouseLocation, size: model.openSize) else { return }
        close()
    }

    private func close() {
        guard model.isExpanded else { return }
        leaveTimer?.invalidate()
        leaveTimer = nil
        panel.ignoresMouseEvents = true
        panel.takesKeyboard = false
        model.notes.save()
        model.clipboard.isSearching = false
        model.isExpanded = false
    }
}
