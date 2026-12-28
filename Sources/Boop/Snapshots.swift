#if DEBUG
import BoopCore
import SwiftUI

/// `swift run Boop --snapshots <folder>` draws the notch in each state, so a change can be seen without clicking around.
@MainActor
enum Snapshots {
    static func write(to folder: URL) {
        let now = Date()
        let song = NowPlaying(player: .music, scriptOutput: "playing\nSong Title\nSome Artist\nAlbum\n214\n83", now: now)
        let event = UpcomingEvent(title: "Team catch-up", start: now.addingTimeInterval(700),
                                  end: now.addingTimeInterval(2_500), isAllDay: false)
        let cover = NSImage(data: samplePicture())
        let closed: [(String, Activity)] = [
            ("closed-idle", .none), ("closed-music", .music), ("closed-charging", .charging(percent: 82)),
            ("closed-low-battery", .lowBattery(percent: 10)),
            ("closed-volume", .volume(level: 0.6, muted: false)), ("closed-brightness", .brightness(level: 0.4)),
            ("closed-headphones", .headphones(name: "AirPods Pro")),
        ]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, activity) in closed {
            save(.sample(activity: activity, song: song, artwork: cover), as: name, in: folder)
        }
        for (name, model) in [("open-empty", NotchModel.sample()), ("open-music", .sample(song: song, artwork: cover)),
                              ("open-event", .sample(song: song, event: event, artwork: cover))] {
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        let clips: [Clip.Content] = [
            .files([URL(fileURLWithPath: "/System/Applications/Calculator.app")]), .image(samplePicture()),
            .text("Remember to bring the charger and the blue notebook on Friday"),
            .text("https://example.com/page"), .files([URL(fileURLWithPath: "/etc/hosts"), URL(fileURLWithPath: "/etc/shells")]),
        ]
        for (name, contents) in [("clips-off", nil), ("clips-empty", []), ("clips", clips)] as [(String, [Clip.Content]?)] {
            let model = NotchModel.sample(song: song, artwork: cover)
            if let contents { model.clipboard.setSample(contents) }
            model.page = .clips
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        let running = Countdown(duration: 1_500, now: now.addingTimeInterval(-420))
        for (name, countdown) in [("timer-start", nil), ("timer-running", running)] as [(String, Countdown?)] {
            let model = NotchModel.sample(song: song, artwork: cover, countdown: countdown)
            model.page = .timer
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        save(.sample(activity: .timer, countdown: running), as: "closed-timer", in: folder)
        for mood in Mood.allCases {
            let open = NotchModel.sample(song: song)
            open.face.setSample(mood, gaze: mood == .awake ? CGPoint(x: 0.75, y: -0.5) : .zero)
            open.page = .boop
            open.isExpanded = true
            save(open, as: "boop-\(mood.rawValue)", in: folder)
            let closed = NotchModel.sample(activity: mood == .grooving ? .music : .face, song: song, artwork: cover)
            closed.face.setSample(mood)
            save(closed, as: "closed-boop-\(mood.rawValue)", in: folder)
        }
        for (name, model) in chats() { save(model, as: name, in: folder) }
        let dropping = NotchModel.sample(song: song, artwork: cover)
        dropping.page = .clips
        dropping.isExpanded = true
        dropping.isDropTarget = true
        save(dropping, as: "clips-drop", in: folder)
        saveMotion(.sample(activity: .music, song: song, artwork: cover), in: folder)
    }

    private static func chats() -> [(String, NotchModel)] {
        let answer = "Use **Control–Command–Space**. It opens the *Character Viewer*, where you can search by name. In code, "
            + "`\\u{1F600}` works too, and [Unicode](https://unicode.org) lists them all."
        let states: [(String, Bool, [(String, [ClaudeStream.Event])])] = [
            ("chat-key", false, []), ("chat-empty", true, []), ("chat-thinking", true, [("How do I type an emoji?", [])]),
            ("chat", true, [("How do I type an emoji?", [.text(answer), .finished]), ("And an accent, like é?", [.text("Hold down"), .text(" the **e** key and pick one"),])]),
            ("chat-problem", true, [("How do I type an emoji?", [.failed(.busy)])]),
            ("chat-refused", true, [("Something it won't answer", [.refused])]),
        ]
        return states.map { name, hasKey, exchanges in
            let model = NotchModel.sample()
            model.chat.setSample(hasKey: hasKey, exchanges)
            model.page = .chat
            model.isExpanded = true
            return (name, model)
        }
    }

    /// Types a question the way a person would and sends it to a stand-in for the API, given by BOOP_TEST_API.
    private static func tryChat(_ model: NotchModel, in panel: NotchPanel) {
        guard let url = ProcessInfo.processInfo.environment["BOOP_TEST_API"].flatMap(URL.init(string:)) else { return }
        model.chat.client.url = url
        model.chat.readKey = { "sk-ant-test" }
        func press(_ text: String, code: UInt16 = 0, _ flags: NSEvent.ModifierFlags = []) {
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                guard let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                                                   windowNumber: panel.windowNumber, context: nil, characters: text,
                                                   charactersIgnoringModifiers: text, isARepeat: false, keyCode: code) else { continue }
                NSApp.postEvent(event, atStart: false)
            }
        }
        Task {
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            await pause(0.5)
            panel.takesKeyboard = true
            panel.makeKey()
            model.chat.focus()
            await pause(0.3)
            for letter in "Hello " { press(String(letter)) }
            await pause(0.3)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("from the notch", forType: .string)
            press("v", code: 9, .command)
            await pause(0.3)
            print("Chat test: key window \(panel.isKeyWindow), draft \"\(model.chat.draft)\"")
            press("\r", code: 36)
            for _ in 0..<20 where model.chat.conversation.turns.last?.state != .done { await pause(0.2) }
            print("Chat test: \(model.chat.conversation.turns.map { "\($0.question) -> \($0.answer) (\($0.state))" })")
            fflush(stdout)
        }
    }

    /// Shows the open notch on screen over a busy background until the process is stopped. Glass needs the
    /// real screen to be judged, because the blur is made by the window server.
    static func demo(page: Page) {
        let now = Date()
        let song = NowPlaying(player: .music, scriptOutput: "playing\nSong Title\nSome Artist\nAlbum\n214\n83", now: now)
        let model = NotchModel.sample(song: song, artwork: NSImage(data: samplePicture()))
        model.face.setSample(.awake)
        model.clipboard.setSample([.text("Remember to bring the charger on Friday"), .text("https://example.com/page"), .image(samplePicture())])
        if page == .chat { model.chat.setSample(hasKey: true) }
        model.page = page
        model.isExpanded = true
        let screen = NSScreen.screens[0].frame
        let back = NSWindow(contentRect: screen, styleMask: .borderless, backing: .buffered, defer: false)
        back.level = .floating
        back.contentView = NSHostingView(rootView: ZStack {
            LinearGradient(colors: [.cyan, .white, .pink, .yellow], startPoint: .leading, endPoint: .trailing)
            Text(String(repeating: "The quick brown fox jumps over the lazy dog. ", count: 60)).font(.system(size: 22, weight: .bold))
                .foregroundStyle(.black)
        }.ignoresSafeArea())
        back.orderFrontRegardless()
        let panel = NotchPanel()
        panel.contentView = NSHostingView(rootView: NotchView(model: model))
        let size = NotchGeometry.windowSize
        panel.setFrame(CGRect(x: screen.midX - size.width / 2, y: screen.maxY - size.height, width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        print("Reduce Transparency: \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)")
        fflush(stdout)
        if page == .chat { tryChat(model, in: panel) }
        NSApplication.shared.run()
    }

    private static func samplePicture() -> Data {
        let image = NSImage(size: CGSize(width: 300, height: 200), flipped: false) { rect in
            NSGradient(starting: .systemOrange, ending: .systemPurple)?.draw(in: rect, angle: 60)
            return true
        }
        return image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?
            .representation(using: .png, properties: [:]) ?? Data()
    }

    /// Frames of the notch opening and closing, to check that nothing jumps on the way.
    private static func saveMotion(_ model: NotchModel, in folder: URL) {
        let (window, view) = makeWindow(model)
        window.orderFrontRegardless()
        wait(0.3)
        for (name, expanded) in [("motion-open", true), ("motion-close", false)] {
            let start = Date()
            model.isExpanded = expanded
            for step in 1...8 {
                wait(max(0.005, start.addingTimeInterval(Double(step) * 0.05).timeIntervalSinceNow))
                let elapsed = Int(Date().timeIntervalSince(start) * 1_000)
                draw(view, as: "\(name)-\(step)-\(elapsed)ms", in: folder)
            }
            wait(0.6)
        }
        window.close()
    }

    private static func save(_ model: NotchModel, as name: String, in folder: URL) {
        let (window, view) = makeWindow(model)
        wait(0.3)
        draw(view, as: name, in: folder)
        window.close()
    }

    private static func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    /// A real window rather than ImageRenderer, which leaves scroll views blank.
    private static func makeWindow(_ model: NotchModel) -> (NSWindow, NSView) {
        let size = NotchGeometry.windowSize
        let view = NSHostingView(rootView: NotchView(model: model)
            .frame(width: size.width, height: size.height)
            .background(Color(red: 0.55, green: 0.65, blue: 0.85)))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        return (window, view)
    }

    private static func draw(_ view: NSView, as name: String, in folder: URL) {
        let size = view.bounds.size
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            print("Could not draw \(name)")
            return
        }
        bitmap.size = size
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
    }
}
#endif
