#if DEBUG
import AVFoundation
import BoopCore
import SceneKit
import SwiftUI

/// `swift run Boop --snapshots <folder>` draws the notch in each state, so a change can be seen without clicking around.
@MainActor
enum Snapshots {
    static func write(to folder: URL) {
        let now = Date()
        let song = NowPlaying(player: .music, scriptOutput: "playing\nSong Title\nSome Artist\nAlbum\n214\n83\ntrue\noff\ntrue", now: now)
        let event = UpcomingEvent(title: "Team catch-up", start: now.addingTimeInterval(700),
                                  end: now.addingTimeInterval(2_500), isAllDay: false)
        let cover = NSImage(data: samplePicture())
        let closed: [(String, Activity)] = [
            ("closed-idle", .none), ("closed-music", .music), ("closed-charging", .charging(percent: 82)),
            ("closed-low-battery", .lowBattery(percent: 10)),
            ("closed-volume", .volume(level: 0.6, muted: false)), ("closed-brightness", .brightness(level: 0.4)),
            ("closed-headphones", .headphones(name: "AirPods Pro")), ("closed-charging-detail", .charging(percent: 82, detail: "96 W, 1 h 5 min")),
            ("closed-title", .songTitle("Song Title")), ("closed-download", .download(name: "film.mp4", size: "34 MB")),
            ("closed-task", .task(name: "npm run build", start: Date().addingTimeInterval(-73))), ("closed-says", .says("Claude needs your OK")), ("closed-notice", .notice(symbol: "mic.fill", text: "Microphone on")), ("closed-long", .notice(symbol: "hammer.fill", text: "The build is done and it took quite a while")),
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
        var watch = Stopwatch()
        watch.toggle(now: now.addingTimeInterval(-75))
        watch.lap(now: now.addingTimeInterval(-30))
        watch.toggle(now: now)
        for (name, mode) in [("time-several", TimeModel.Mode.timer), ("time-focus", .focus), ("time-focus-start", .focus), ("time-stopwatch", .stopwatch), ("time-clocks", .clocks)] {
            let model = NotchModel.sample()
            model.time.setSample(name == "time-several" ? [running, Countdown(duration: 300, now: now), Countdown(duration: 5_000, now: now)] : name == "time-focus" ? [running] : [],
                                 mode: mode, focus: name == "time-focus" ? FocusSession() : nil,
                                 clocks: ["America/New_York", "Europe/London", "Asia/Tokyo"], watch: watch)
            model.time.setLog(rounds: 7)
            model.page = .timer
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        let today = NotchModel.sample(event: event)
        func planned(_ title: String, _ from: Double, _ to: Double, _ call: String? = nil) -> UpcomingEvent {
            UpcomingEvent(title: title, start: now.addingTimeInterval(from * 60), end: now.addingTimeInterval(to * 60), isAllDay: false, call: call.flatMap(URL.init))
        }
        today.calendar.setSample([planned("Design review", -10, 20, "https://meet.google.com/abc-defg-hij"), planned("Lunch with Sam", 90, 150), planned("Dentist", 200, 230)],
                                 tasks: [.init(id: "1", title: "Send the invoice", due: now), .init(id: "2", title: "Water the plants", due: now, isDone: true)])
        for (name, model, page) in [("today", today, Page.today), ("today-off", .sample(), .today), ("tools", .sample(), .tools), ("tools-empty", .sample(), .tools)] {
            if name == "tools" { model.tools.setSample() }
            model.page = page
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        save(.sample(activity: .event, event: event), as: "closed-event", in: folder)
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
        let proud = NotchModel.sample()
        proud.time.setLog(rounds: 10)
        proud.face.gift = .bowTie
        proud.page = .boop
        proud.isExpanded = true
        save(proud, as: "boop-gift", in: folder)
        proud.face.gift = .none
        for (name, draft) in [("chat-empty", ""), ("chat", "How do I type an emoji?"), ("chat-app", "How do I type an emoji?")] {
            let model = NotchModel.sample()
            model.chat.findApp = { name == "chat-app" }
            model.chat.lookForApp()
            model.chat.draft = draft
            model.page = .chat
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        for (name, texts) in [("notes-empty", []), ("notes", ["Groceries\nOat milk\nCoffee beans\nLemons\nBread, the dark one", "Ideas for the talk", "Call the dentist on Monday about moving the appointment"])] {
            let model = NotchModel.sample()
            model.notes.setSample(texts)
            model.page = .notes
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        for step in WelcomeView.Step.allCases {
            let model = NotchModel.sample()
            model.face.setSample(step == .done ? .proud : .awake)
            save(WelcomeView(model: model, step: step) {}, size: GlassWindow.tourSize, as: "welcome-\(step.rawValue + 1)", in: folder)
        }
        for section in SettingsView.Section.allCases {
            let model = NotchModel.sample()
            model.time.setSample(clocks: ["Asia/Tokyo"])
            if section == .general { model.updater.setSample("9.0.0") }
            save(SettingsView(model: model, section: section), size: GlassWindow.settingsSize, as: "settings-\(section.rawValue)", in: folder)
        }
        for theme in Theme.allCases {
            Settings.theme = theme
            let model = NotchModel.sample(song: song, artwork: cover)
            model.isExpanded = true
            save(model, as: "theme-\(theme.rawValue)", in: folder)
        }
        Settings.theme = .glass
        for (name, page) in [("custom-timer", Page.timer), ("custom-music", .music)] {
            (Settings.theme, Settings.notchColor, Settings.accent, Settings.corners) = (.color, Tint(hex: "#1D4ED8")!, Tint(hex: "#FACC15")!, 40)
            let model = NotchModel.sample(song: song, artwork: cover)
            model.page = page
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        (Settings.theme, Settings.accent, Settings.corners) = (.glass, Settings.usualAccent, 26)
        for size in NotchGeometry.Size.allCases {
            Settings.size = size
            let model = NotchModel.sample(song: song, event: event, artwork: cover)
            model.isExpanded = true
            save(model, as: "size-\(size.rawValue)", in: folder)
        }
        Settings.size = .regular
        for style in FaceStyle.allCases {
            let model = NotchModel.sample(activity: .face)
            model.face.setSample(.awake, style: style)
            save(model, as: "face-\(style.rawValue)", in: folder)
        }
        for mood in [Mood.awake, .asleep, .happy] {
            let model = NotchModel.sample(activity: .face)
            model.geometry.centersFace = true
            model.face.setSample(mood)
            save(model, as: "middle-\(mood.rawValue)", in: folder)
        }
        let singing = NotchModel.sample()
        singing.music.setSample(song, artwork: cover, lyrics: Lyrics("[00:10.00] Words that are being sung right now"))
        singing.isExpanded = true
        save(singing, as: "lyrics", in: folder)
        for (name, size) in [("mirror", NotchGeometry.Size.regular), ("mirror-large", .large)] {
            Settings.size = size
            let model = NotchModel.sample(event: event)
            model.page = .tools
            model.isExpanded = true
            model.tools.mirror.setSample()
            save(model, as: name, in: folder)
        }
        Settings.size = .regular
        let asking = NotchModel.sample()
        asking.page = .chat
        asking.chat.topic = "Error: the file couldn't be opened\nbecause it doesn't exist"
        asking.chat.draft = "What does this mean?"
        asking.isExpanded = true
        save(asking, as: "chat-topic", in: folder)
        let searching = NotchModel.sample()
        searching.clipboard.setSample(clips)
        searching.clipboard.isSearching = true
        searching.clipboard.search = "charger"
        searching.page = .clips
        searching.isExpanded = true
        save(searching, as: "clips-search", in: folder)
        for coat in Coat.allCases where coat != .pink { savePortrait(Outfit(coat: coat), as: "coat-\(coat.rawValue)", in: folder) }
        for ears in Outfit.Ears.allCases where ears != .none { savePortrait(Outfit(ears: ears), as: "ears-\(ears.rawValue)", in: folder) }
        for extra in Outfit.Extra.allCases where extra != .none { savePortrait(Outfit(extra: extra, extraColor: extra.bestColor), as: "wears-\(extra.rawValue)", in: folder) }
        savePortrait(Outfit(fur: Tint(hex: "#FFFFFF"), eyes: Tint(hex: "#3B82F6")!, ears: .bunny, extra: .glasses), as: "outfit-white", in: folder)
        savePortrait(Outfit(fur: Tint(hex: "#26262B"), eyes: Tint(hex: "#D9A514")!, ears: .cat, extra: .bow), as: "outfit-black", in: folder)
        savePortrait(Outfit(coat: .sky, ears: .bear, extra: .crown, extraColor: Tint(hex: "#F5B921")!), as: "outfit-crown", in: folder)
        savePortraits(in: folder)
        let dropping = NotchModel.sample(song: song, artwork: cover)
        dropping.page = .clips
        dropping.isExpanded = true
        dropping.isDropTarget = true
        save(dropping, as: "clips-drop", in: folder)
        saveMotion(.sample(activity: .music, song: song, artwork: cover), in: folder)
    }

    /// Checks what can be checked without playing a song: the scripts against the installed players, and this Mac's own sound output.
    private static func tryMusic() {
        for player in Player.allCases where NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.bundleID) != nil {
            var commands = ["playpause", "next track", "set player position to 5"]
            commands += [true, false].flatMap { [player.shuffleCommand($0), player.favoriteCommand($0)].compactMap { $0 } }
            commands += [RepeatMode.off, .all, .one].map(player.repeatCommand)
            let scripts = [player.stateScript] + commands.map { "tell application \"\(player.rawValue)\"\n\($0)\nend tell" }
            let broken = scripts.filter { script in
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
                process.arguments = ["-o", NSTemporaryDirectory() + "boop-check.scpt", "-e", script]
                guard (try? process.run()) != nil else { return true }
                process.waitUntilExit()
                return process.terminationStatus != 0
            }
            print("Music test: \(player.rawValue) understands \(scripts.count - broken.count) of \(scripts.count) scripts")
            broken.forEach { print("Broken: \($0)") }
        }
        let sound = VolumeMonitor()
        sound.start()
        print("Music test: outputs \(sound.outputs.map(\.name)), using \(sound.output?.name ?? "none")")
        if let before = sound.level {
            sound.set(level: 0.25)
            print("Music test: volume set to \(sound.level ?? -1)")
            sound.set(level: before)
        } else {
            print("Music test: this output has no volume")
        }
        fflush(stdout)
    }

    /// Types two notes, deletes one, undoes that, and reads back what is on disk.
    private static func tryNotes(_ model: NotchModel, in panel: NotchPanel) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("boop-notes-\(UUID().uuidString)")
        model.notes.start(in: folder)
        Task {
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            @MainActor func saved() -> [String] {
                let copy = NotesModel()
                copy.start(in: folder)
                return copy.book.notes.map(\.text)
            }
            await pause(0.5)
            panel.takesKeyboard = true
            panel.makeKey()
            model.notes.focus()
            await pause(0.4)
            for letter in "Milk\rEggs" { press(String(letter), code: letter == "\r" ? 36 : 0, in: panel) }
            await pause(0.4)
            model.notes.add()
            await pause(0.4)
            for letter in "Second" { press(String(letter), in: panel) }
            for _ in 0..<40 where saved().first != "Second" { await pause(0.2) } // saved by itself, on a slow Mac a little later
            print("Notes typed: \(saved())")
            model.notes.removeCurrent()
            model.notes.save()
            print("Notes after deleting: \(saved())")
            model.notes.restore()
            model.notes.save()
            print("Notes after undoing: \(saved())")
            try? Data("broken".utf8).write(to: folder.appendingPathComponent("notes.json"))
            let copy = NotesModel()
            copy.start(in: folder)
            let kept = (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.contains { $0.hasPrefix("notes-damaged") } ?? false
            print("Damaged notes kept: \(kept), said so: \(copy.problem != nil)")
            fflush(stdout)
        }
    }

    private static func press(_ text: String, code: UInt16 = 0, _ flags: NSEvent.ModifierFlags = [], in panel: NSPanel) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                                               windowNumber: panel.windowNumber, context: nil, characters: text,
                                               charactersIgnoringModifiers: text, isARepeat: false, keyCode: code) else { continue }
            NSApp.postEvent(event, atStart: false)
        }
    }

    /// Types and pastes a question the way a person would, and prints the link instead of opening it.
    private static func tryChat(_ model: NotchModel, in panel: NotchPanel) {
        // Pretends the Claude app is there but won't open, so both links are seen.
        model.chat.findApp = { true }
        model.chat.lookForApp()
        model.chat.open = { url in
            print("Chat test: \(url)")
            fflush(stdout)
            return url.scheme == "https"
        }
        Task {
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            await pause(0.5)
            panel.takesKeyboard = true
            panel.makeKey()
            model.chat.focus()
            await pause(0.3)
            for letter in "Hello " { press(String(letter), in: panel) }
            await pause(0.3)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("from the notch", forType: .string)
            press("v", code: 9, .command, in: panel)
            await pause(0.3)
            if ProcessInfo.processInfo.environment["BOOP_SEND"] != nil { press("\r", code: 36, in: panel) }
        }
    }

    /// Counts the frames of the 3D Boop on a real screen: some while idle, all of them for a boop, none once closed.
    private static func countFrames(_ model: NotchModel) {
        Task {
            func frames(over seconds: Double) async -> Int {
                let before = CharacterScene.Puppet.frames, start = Date()
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                return Int((Double(CharacterScene.Puppet.frames - before) / Date().timeIntervalSince(start)).rounded())
            }
            _ = await frames(over: 3)
            let idle = await frames(over: 2)
            model.face.boop()
            let booped = await frames(over: 0.7)
            model.isExpanded = false
            _ = await frames(over: 1)
            let closed = await frames(over: 2)
            print("Motion reduced: \(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)")
            print("Frames a second: idle \(idle), booped \(booped), closed \(closed)")
            fflush(stdout)
        }
    }

    /// The longest the main thread keeps a frame waiting while the notch opens, closes and turns pages.
    private static func measureStalls(_ model: NotchModel) {
        Task {
            var last = Date(), longest = 0.0
            let ticker = Timer(timeInterval: 0.004, repeats: true) { _ in
                let now = Date()
                longest = max(longest, now.timeIntervalSince(last))
                last = now
            }
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            await pause(4) // the 3D Boop is built by then
            RunLoop.main.add(ticker, forMode: .common)
            func longestStall(_ change: () -> Void) async -> Int {
                await pause(0.2)
                (last, longest) = (Date(), 0)
                change()
                await pause(0.7)
                return Int(longest * 1_000)
            }
            for round in 1...2 {
                let close = await longestStall { model.isExpanded = false }
                let open = await longestStall { model.isExpanded = true }
                var turn = 0
                for page in Page.allCases { turn = max(turn, await longestStall { model.page = page }) }
                print("Longest stall, round \(round): opening \(open) ms, closing \(close) ms, turning pages \(turn) ms")
            }
            fflush(stdout)
        }
    }

    /// Leaving a page to type on gives the keyboard back to the app in use, without the notch leaving the screen.
    private static func tryKeyboard(_ panel: NotchPanel) {
        Task { @MainActor in
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            var heard = 0
            let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                heard += 1
                return nil
            }
            @MainActor func type() async -> Int {
                heard = 0
                for isDown in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: 7, keyDown: isDown)?.post(tap: .cghidEventTap) }
                await pause(0.6)
                return heard
            }
            /// How often the notch leaves the screen in the second after something is done.
            @MainActor func blinks(_ change: @MainActor () -> Void) async -> Int {
                var missing = 0
                let watch = panel.observe(\.isVisible) { panel, _ in if !panel.isVisible { missing += 1 } }
                change()
                await pause(1)
                watch.invalidate()
                return missing
            }
            /// What the listener, an app of its own, has heard so far.
            func heardThere() -> Int { (try? String(contentsOfFile: "/tmp/heard", encoding: .utf8)).flatMap { Int($0) } ?? -1 }
            await pause(2)
            for isInFront in [false, true] {
                if isInFront {
                    NSApp.activate(ignoringOtherApps: true)
                } else {
                    NSWorkspace.shared.runningApplications.first { $0.localizedName == "listener" }?.activate(options: .activateIgnoringOtherApps)
                }
                await pause(1)
                let wasInFront = NSWorkspace.shared.frontmostApplication == .current, start = heardThere()
                panel.takesKeyboard = true
                panel.makeKey()
                await pause(0.5)
                let here = await type(), there = heardThere()
                let missing = await blinks { panel.takesKeyboard = false }
                let after = await type()
                print("Keyboard test: Boop in front \(wasInFront), typing here \(here) and \(there - start), left \(after) and \(heardThere() - there), "
                    + "blinks \(missing), hidden \(NSApp.isHidden), visible \(panel.isVisible)")
            }
            // The way it used to be done, to know that a blink would be seen.
            let old = await blinks {
                panel.orderOut(nil)
                panel.orderFrontRegardless()
            }
            print("Keyboard test: hiding it on purpose, blinks: \(old)")
            print("Keyboard test: done")
            fflush(stdout)
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
    }

    /// Prints how much each picture differs from an earlier one of the same name.
    static func compare(_ old: URL, with new: URL) {
        func pixels(_ url: URL) -> (CGSize, [UInt8])? {
            guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
            var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
            let isDrawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
                guard let context = CGContext(data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                return true
            }
            return isDrawn ? (CGSize(width: image.width, height: image.height), bytes) : nil
        }
        func names(in folder: URL) -> Set<String> {
            // Photos of the screen and pictures taken mid-motion are never twice the same.
            Set(((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasSuffix(".png") && !$0.hasPrefix("screen-") && !$0.hasPrefix("motion-") })
        }
        let before = names(in: old), after = names(in: new)
        for name in after.subtracting(before).sorted() { print("- new: \(name)") }
        for name in before.subtracting(after).sorted() { print("- gone: \(name)") }
        for name in after.intersection(before).sorted() {
            guard let a = pixels(old.appendingPathComponent(name)), let b = pixels(new.appendingPathComponent(name)) else { continue }
            guard a.0 == b.0 else {
                print("- resized: \(name)")
                continue
            }
            // Most pictures are the same to the last byte, and plain pointers keep the rest quick in a debug build.
            guard a.1 != b.1 else { continue }
            var changed = 0
            a.1.withUnsafeBufferPointer { a in
                b.1.withUnsafeBufferPointer { b in
                    var i = 0
                    while i < a.count {
                        if a[i] != b[i] || a[i + 1] != b[i + 1] || a[i + 2] != b[i + 2] || a[i + 3] != b[i + 3] {
                            let most = max(abs(Int(a[i]) - Int(b[i])), abs(Int(a[i + 1]) - Int(b[i + 1])), abs(Int(a[i + 2]) - Int(b[i + 2])), abs(Int(a[i + 3]) - Int(b[i + 3])))
                            if most > 12 { changed += 1 }
                        }
                        i += 4
                    }
                }
            }
            let share = Double(changed) / Double(a.1.count / 4) * 100
            if share > 0.05 { print("- changed: \(name), \(String(format: "%.1f", share))%") }
        }
    }

    /// Fetches the latest release the way an update would, without putting it anywhere.
    static func tryUpdate() {
        Task {
            guard let release = await Updater.latest() else {
                print("Update test: no release found")
                exit(1)
            }
            do {
                let app = try await Updater.download(release)
                print("Update test: \(release.version) arrived whole at \(app.lastPathComponent)")
                exit(0)
            } catch {
                print("Update test: \(error)")
                exit(1)
            }
        }
        RunLoop.main.run()
    }

    /// Shows the open notch on screen over a busy background until the process is stopped. Glass needs the
    /// real screen to be judged, because the blur is made by the window server.
    /// The mirror gets a picture every time, not only the first. The screen stands in for a camera, which test Macs don't have.
    private static func tryCamera(_ model: NotchModel) {
        /// From 0, all the same, to 1. Without a picture there is only dark glass here.
        func contrast() async -> Double {
            let screen = NSScreen.main?.frame ?? .zero, file = FileManager.default.temporaryDirectory.appendingPathComponent("mirror.png")
            _ = await Shell.run("/usr/sbin/screencapture", ["-x", "-R\(Int(screen.midX) - 180),70,120,120", file.path])
            guard let data = try? Data(contentsOf: file), let image = NSBitmapImageRep(data: data) else { return -1 }
            var lights: [CGFloat] = []
            for x in stride(from: 0, to: image.pixelsWide, by: 3) {
                for y in stride(from: 0, to: image.pixelsHigh, by: 3) { lights.append(image.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB)?.brightnessComponent ?? 0) }
            }
            return Double((lights.max() ?? 0) - (lights.min() ?? 0))
        }
        Task { @MainActor in
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            let mirror = model.tools.mirror
            await pause(1)
            for (round, rest) in [1.5, 0, 0.05, 0.3, 1.5, 0].enumerated() {
                mirror.setSample { AVCaptureScreenInput(displayID: CGMainDisplayID()) }
                await pause(3)
                let seen = await contrast()
                print("Camera test \(round + 1): picture \(seen > 0.3) (\(String(format: "%.2f", seen))), problem \(mirror.problem ?? "none")")
                fflush(stdout)
                mirror.turnOff()
                await pause(rest)
            }
            mirror.setSample { nil }
            await pause(1)
            print("Camera test: without a camera on \(mirror.isOn), problem \(mirror.problem ?? "none")")
            print("Camera test: done")
            fflush(stdout)
        }
    }

    /// Drags the file of the tour to the notch with a real pointer, first to be kept and then to be sent.
    static func tryDrag(_ model: NotchModel) {
        Task { @MainActor in
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            await pause(3)
            guard let window = NSApp.windows.first(where: { $0.title == "Welcome to Boop" }) else { return print("Drag test: no tour") }
            let height = NSScreen.screens[0].frame.height, middle = NSScreen.screens[0].frame.midX
            // Events count from the top of the screen, windows from the bottom.
            let from = CGPoint(x: window.frame.midX, y: height - window.frame.maxY + 386)
            for (name, aside) in [("left", -90.0), ("right", 190.0)] {
                let count = model.clipboard.history.clips.count, picked = NSPasteboard(name: .drag).changeCount
                var story: [String] = []
                var sawOpen = false, sawAirDrop = false
                func post(_ type: CGEventType, _ at: CGPoint) {
                    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
                }
                post(.mouseMoved, from)
                await pause(0.3)
                post(.leftMouseDown, from)
                await pause(0.2)
                let stops = [CGPoint(x: from.x + 12, y: from.y - 12), CGPoint(x: middle, y: 200), CGPoint(x: middle, y: 12), CGPoint(x: middle + aside, y: 90)]
                var last = from
                for stop in stops {
                    for step in 1...20 {
                        let part = Double(step) / 20
                        post(.leftMouseDragged, CGPoint(x: last.x + (stop.x - last.x) * part, y: last.y + (stop.y - last.y) * part))
                        await pause(0.02)
                    }
                    last = stop
                    await pause(0.6)
                    story.append("\(NSPasteboard(name: .drag).changeCount - picked) picked up, buttons \(NSEvent.pressedMouseButtons), pointer \(NSEvent.mouseLocation), open \(model.isExpanded), target \(model.isDropTarget)")
                    (sawOpen, sawAirDrop) = (sawOpen || model.isExpanded, model.isOverAirDrop && model.isDropTarget)
                }
                post(.leftMouseUp, last)
                await pause(1.5)
                print("Drag test: " + story.joined(separator: "\nDrag test: "))
                print("Drag test: \(name), opened: \(sawOpen), over AirDrop: \(sawAirDrop), got: \(model.dropped.map(\.lastPathComponent)), new tiles: \(model.clipboard.history.clips.count - count)")
                fflush(stdout)
                model.dropWasTried()
                post(.mouseMoved, CGPoint(x: middle, y: 500))
                await pause(1.5)
            }
            print("Drag test: done")
            fflush(stdout)
        }
    }

    /// Every quick fix, on every kind of file there is in the folder, by way of the tiles.
    private static func tryFiles(_ model: NotchModel, in folder: URL) {
        Task { @MainActor in
            let clipboard = model.clipboard
            let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).sorted { $0.path < $1.path }
            for group in files.map({ [$0] }) + [files] {
                clipboard.add(files: group)
                guard let clip = clipboard.history.clips.first else { continue }
                for fix in clipboard.fixes(for: clip) {
                    let before = clipboard.history.clips.count
                    clipboard.run(fix, on: clip)
                    for _ in 0..<600 where clipboard.results[clip.id] == nil { try? await Task.sleep(nanoseconds: 50_000_000) }
                    let made = clipboard.history.clips.count > before ? clipboard.history.clips.first : nil
                    print("File test: \(clip.title) | \(fix.rawValue) | \(clipboard.results[clip.id] ?? "never ended") | \(made.map { ClipSharing.shared.files(of: $0).map(\.path).joined(separator: ":") } ?? "-")")
                    fflush(stdout)
                    if let made { clipboard.remove(made) }
                    while clipboard.results[clip.id] != nil { try? await Task.sleep(nanoseconds: 50_000_000) }
                }
            }
            print("File test: done")
            fflush(stdout)
        }
    }

    /// Switches the Claude Code alerts on and off again, to look at the settings file from outside.
    static func tryHooks(_ on: Bool) {
        do { try AssistantSetup.set(on) } catch { print(error.localizedDescription) }
        print("Hooks on: \(AssistantSetup.isOn)")
    }

    /// The mirror stays on once it is, and goes off with the page or the notch.
    private static func tryMirror(_ model: NotchModel) {
        Task { @MainActor in
            func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            let mirror = model.tools.mirror
            await pause(1)
            mirror.setSample()
            await pause(2)
            print("Mirror test: on after 2 s: \(mirror.isOn), height \(Int(model.openSize.height)), stays open: \(model.staysOpen)")
            model.page = .music
            await pause(1)
            print("Mirror test: on after turning the page: \(mirror.isOn), height \(Int(model.openSize.height))")
            model.page = .tools
            await pause(1)
            mirror.setSample()
            await pause(1)
            model.isExpanded = false
            await pause(1)
            print("Mirror test: on after closing: \(mirror.isOn)")
            fflush(stdout)
        }
    }

    static func demo(page: Page) {
        let now = Date()
        let song = NowPlaying(player: .music, scriptOutput: "playing\nSong Title\nSome Artist\nAlbum\n214\n83\ntrue\noff\ntrue", now: now)
        // Closed with music on, which is how the notch spends most of its day.
        let isClosed = ProcessInfo.processInfo.environment["BOOP_CLOSED"] != nil
        let model = NotchModel.sample(activity: isClosed ? .music : .none, song: song, artwork: NSImage(data: samplePicture()))
        model.face.setSample(isClosed ? .grooving : .awake)
        model.clipboard.setSample([.text("Remember to bring the charger on Friday"), .text("https://example.com/page"), .image(samplePicture())])
        model.page = page
        model.isExpanded = !isClosed
        if ProcessInfo.processInfo.environment["BOOP_FRAMES"] != nil { countFrames(model) }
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
        OwnSpace.hold(panel)
        print("Reduce Transparency: \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)")
        fflush(stdout)
        if page == .music, !isClosed { tryMusic() }
        if ProcessInfo.processInfo.environment["BOOP_STALLS"] != nil { measureStalls(model) }
        if ProcessInfo.processInfo.environment["BOOP_MIRROR"] != nil { tryMirror(model) }
        if let files = ProcessInfo.processInfo.environment["BOOP_FILES"] { tryFiles(model, in: URL(fileURLWithPath: files)) }
        if ProcessInfo.processInfo.environment["BOOP_CAMERA"] != nil { tryCamera(model) }
        if ProcessInfo.processInfo.environment["BOOP_KEYS"] != nil { tryKeyboard(panel) }
        else if page == .chat { tryChat(model, in: panel) }
        if page == .notes { tryNotes(model, in: panel) }
        NSApplication.shared.run()
    }

    /// The 3D Boop in every mood. Rendered on its own, because window snapshots leave 3D views blank.
    private static func savePortraits(in folder: URL) {
        func save(_ character: CharacterScene, as name: String, side: Double = 720) {
            let renderer = SCNRenderer(device: nil)
            renderer.scene = character.scene
            renderer.pointOfView = character.camera
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: side, height: side), antialiasingMode: .multisampling4X)
            let data = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?.representation(using: .png, properties: [:])
            try? data?.write(to: folder.appendingPathComponent(name + ".png"))
        }
        func render(_ pose: CharacterPose, as name: String) {
            let character = CharacterScene()
            character.show(pose)
            save(character, as: name)
        }
        // A boop, every 1/30 of a second: pressed, let go after 0.1 s, awake again after 0.75 s.
        let booped = CharacterScene()
        for frame in 0..<30 {
            if frame == 1 { booped.take(.init(isPressed: true)) }
            if frame == 4 { booped.take(.init(mood: .booped, boops: 1)) }
            if frame == 26 { booped.take(.init(boops: 1)) }
            if frame > 0 { for _ in 0..<2 { booped.advance(by: 1.0 / 60) } }
            save(booped, as: String(format: "boop-frame-%02d", frame), side: 240)
        }
        for mood in Mood.allCases { render(.init(mood: mood), as: "3d-\(mood.rawValue)") }
        render(.init(gaze: CGPoint(x: 1, y: 0.4)), as: "3d-looking")
        render(.init(isTilted: true), as: "3d-tilted")
        guard ProcessInfo.processInfo.environment["BOOP_BLINKS"] != nil else { return }
        // Halfway lids, for the blink on the website.
        for coat in Coat.allCases {
            let character = CharacterScene(Outfit(coat: coat))
            for step in 0...12 {
                character.show(openness: 1 - Double(step) / 12 * 0.94)
                save(character, as: "blink-\(coat.rawValue)-\(step)")
            }
        }
    }

    private static func savePortrait(_ outfit: Outfit, as name: String, in folder: URL) {
        let character = CharacterScene(outfit), renderer = SCNRenderer(device: nil)
        renderer.scene = character.scene
        renderer.pointOfView = character.camera
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: 480, height: 480), antialiasingMode: .multisampling4X)
        let data = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?.representation(using: .png, properties: [:])
        try? data?.write(to: folder.appendingPathComponent(name + ".png"))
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
        // Away from the music for a while and back: the light and the bar should already be where they belong.
        model.isExpanded = true
        model.page = .notes
        wait(4)
        draw(view, as: "motion-turn-0", in: folder)
        let start = Date()
        model.page = .music
        for step in 1...6 {
            wait(max(0.005, start.addingTimeInterval(Double(step) * 0.12).timeIntervalSinceNow))
            draw(view, as: "motion-turn-\(step)", in: folder)
        }
        window.close()
    }

    private static func save(_ model: NotchModel, as name: String, in folder: URL) {
        let (window, view) = makeWindow(model)
        wait(0.3)
        draw(view, as: name, in: folder)
        window.close()
    }

    private static func save(_ content: some View, size: CGSize, as name: String, in folder: URL) {
        let view = NSHostingView(rootView: content)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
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

    /// How many controls VoiceOver would find in all the pictures, and those it couldn't name.
    private static var controls = 0, nameless: Set<String> = []

    /// Walks through a view the way VoiceOver does.
    private static func listen(to element: Any, in name: String, depth: Int = 0) {
        // SwiftUI's own elements answer the questions without declaring the protocol.
        guard depth < 60, let element = element as? NSObject else { return }
        func ask(_ question: String) -> Any? {
            let selector = NSSelectorFromString(question)
            return element.responds(to: selector) ? element.perform(selector)?.takeUnretainedValue() : nil
        }
        let roles: [NSAccessibility.Role] = [.button, .checkBox, .slider, .popUpButton, .menuButton, .textField, .textArea, .incrementor]
        if let role = ask("accessibilityRole") as? String, roles.contains(where: { $0.rawValue == role }) {
            controls += 1
            let words = ["accessibilityLabel", "accessibilityTitle", "accessibilityPlaceholderValue", "accessibilityHelp"].compactMap { ask($0) as? String }
            if words.allSatisfy(\.isEmpty) { nameless.insert("\(role) in \(name)") }
            // The two arrows of a stepper are macOS's own, and it describes them itself.
            if role == NSAccessibility.Role.incrementor.rawValue { return }
        }
        for child in ask("accessibilityChildren") as? [Any] ?? [] { listen(to: child, in: name, depth: depth + 1) }
    }

    /// Views only describe themselves once something like VoiceOver asks the app to.
    static func pretendVoiceOverIsOn() {
        let app = NSApplication.shared, name = NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")
        app.accessibilitySetValue(true, forAttribute: name)
        app.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXManualAccessibility"))
    }

    /// True if everything has a name.
    static func reportControls() -> Bool {
        print("VoiceOver finds \(controls) controls, \(nameless.count) of them without a name")
        for item in nameless.sorted() { print("- \(item)") }
        return controls > 0 && nameless.isEmpty
    }

    private static func draw(_ view: NSView, as name: String, in folder: URL) {
        listen(to: view, in: name)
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
