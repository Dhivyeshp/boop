import AppKit
import BoopCore
import UniformTypeIdentifiers

/// Remembers what is copied while it is turned on. It is written to disk only if that is asked for.
@MainActor
final class ClipboardMonitor: ObservableObject {
    @Published private(set) var history = ClipHistory() { didSet { saveSoon() } }
    @Published private(set) var isOn = false

    @Published var search = ""
    /// Searching needs the keyboard, which other things on this page must not take.
    @Published var isSearching = false { didSet { if !isSearching { search = "" } } }

    var found: [Clip] { search.isEmpty ? history.clips : history.clips.filter { $0.matches(search) } }

    private var saving: Task<Void, Never>?
    private let pasteboard = NSPasteboard.general
    private var seen = 0
    private var timer: Timer?
    private var interval = PowerBudget.pluggedIn.clipboardInterval

    func start() {
        guard timer == nil else { return }
        isOn = true
        load()
        seen = pasteboard.changeCount // what was copied before turning this on stays out
        // macOS has no notification for this; comparing a counter costs next to nothing.
        schedule()
    }

    /// Looks less often when power is short.
    func setInterval(_ interval: Double) {
        guard interval != self.interval else { return }
        self.interval = interval
        if timer != nil { schedule() }
    }

    private func schedule() {
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.check() }
        }
        timer.tolerance = interval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isOn = false
        history.forget()
        save()
    }

    private func check() {
        guard timer != nil, pasteboard.changeCount != seen else { return }
        seen = pasteboard.changeCount
        // Whatever is in front is almost always what was copied from.
        if let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, Settings.ignoredApps.contains(app) { return }
        guard !ClipHistory.isPrivate(types: (pasteboard.types ?? []).map(\.rawValue)),
              let content = read() else { return }
        history.add(content)
    }

    private func read() -> Clip.Content? {
        if let files = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !files.isEmpty { return .files(files) }
        // Text before images: spreadsheets and documents offer a picture of the text too.
        if let text = pasteboard.string(forType: .string), !text.isEmpty { return .text(text) }
        if let png = pasteboard.data(forType: .png) { return .image(png) }
        if let tiff = pasteboard.data(forType: .tiff),
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) { return .image(png) }
        return nil
    }

    // MARK: Actions

    func copy(_ clip: Clip) {
        pasteboard.clearContents()
        switch clip.content {
        case let .files(urls): pasteboard.writeObjects(urls.map { $0 as NSURL })
        case let .text(text): pasteboard.setString(text, forType: .string)
        case let .image(data): pasteboard.setData(data, forType: .png)
        }
        seen = pasteboard.changeCount // our own copy; leave the order alone while the pointer is on it
    }

    /// Files dropped on the notch are kept even while copying isn't watched: dropping them is asking for it.
    func add(files: [URL]) { history.add(.files(files)) }

    /// A tile for each of the files, where they were in one.
    func split(_ clip: Clip) {
        guard case let .files(urls) = clip.content else { return }
        history.remove(clip.id)
        urls.reversed().forEach { history.add(.files([$0])) }
    }

    /// What is being made from which clip, and then how that went.
    @Published private(set) var working: Set<Clip.ID> = []
    @Published private(set) var results: [Clip.ID: String] = [:]

    func fixes(for clip: Clip) -> [FileFix] {
        switch clip.content {
        case .text: return []
        case .image: return FileFix.allCases
        case let .files(urls): return FileFix.fitting(urls)
        }
    }

    /// The result becomes a tile of its own, next to the original.
    func run(_ fix: FileFix, on clip: Clip) {
        guard !working.contains(clip.id) else { return }
        working.insert(clip.id)
        Task {
            let result = await FileFixer.run(fix, on: ClipSharing.shared.files(of: clip))
            working.remove(clip.id)
            if let files = result?.files, !files.isEmpty { history.add(.files(files)) }
            results[clip.id] = result?.words ?? "That didn't work"
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            results[clip.id] = nil
        }
    }

    // MARK: Keeping them after quitting

    private static var file: URL { NotesModel.folder.appendingPathComponent("clips.json") }

    private func load() {
        guard Settings.storesClips, history.clips.isEmpty, let data = try? Data(contentsOf: Self.file),
              let old = try? ClipHistory(stored: data) else { return }
        history = old
    }

    private func saveSoon() {
        guard Settings.storesClips, isOn else { return }
        saving?.cancel()
        saving = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if !Task.isCancelled { self?.save() }
        }
    }

    /// Writes the list, or removes the file when nothing should be kept.
    func save() {
        saving?.cancel()
        guard Settings.storesClips, isOn, !history.clips.isEmpty, let data = try? history.stored() else {
            try? FileManager.default.removeItem(at: Self.file)
            return
        }
        try? FileManager.default.createDirectory(at: NotesModel.folder, withIntermediateDirectories: true)
        try? data.write(to: Self.file, options: [.atomic, .completeFileProtection])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.file.path)
    }

    func togglePin(_ clip: Clip) { history.togglePin(clip.id) }

    func remove(_ clip: Clip) { history.remove(clip.id) }
    func clear() { history.clear() }

    func removeMissingFiles() {
        var kept = history
        kept.removeMissingFiles { FileManager.default.fileExists(atPath: $0.path) }
        if kept.clips.count != history.clips.count { history = kept }
    }

    #if DEBUG
    func setSample(_ contents: [Clip.Content]) {
        isOn = true
        contents.reversed().forEach { history.add($0) }
    }
    #endif
}

extension Clip {
    var isText: Bool { if case .text = content { return true } else { return false } }

    /// What is handed over when the tile is dragged out. Several files go through `FilesHandle`.
    var dragItem: NSItemProvider {
        switch content {
        case let .files(urls): return NSItemProvider(object: urls[0] as NSURL)
        case let .text(text): return NSItemProvider(object: (link as NSURL?) ?? text as NSString)
        case let .image(data):
            let provider = NSItemProvider()
            provider.suggestedName = "Image.png"
            provider.registerDataRepresentation(forTypeIdentifier: UTType.png.identifier, visibility: .all) { done in
                done(data, nil)
                return nil
            }
            return provider
        }
    }
}

extension Settings {
    @Stored("storesClips") static var storesClips = false
    /// Apps to look away from, by bundle identifier.
    @Stored("ignoredApps") static var ignoredApps: [String] = []
}
