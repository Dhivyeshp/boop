import AppKit
import BoopCore
import UniformTypeIdentifiers

/// Remembers what is copied while it is turned on. Nothing is written to disk.
@MainActor
final class ClipboardMonitor: ObservableObject {
    @Published private(set) var history = ClipHistory()
    @Published private(set) var isOn = false

    private let pasteboard = NSPasteboard.general
    private var seen = 0
    private var timer: Timer?
    private var interval = PowerBudget.pluggedIn.clipboardInterval

    func start() {
        guard timer == nil else { return }
        isOn = true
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
        history.clear()
    }

    private func check() {
        guard timer != nil, pasteboard.changeCount != seen else { return }
        seen = pasteboard.changeCount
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
    func add(file: URL) { history.add(.files([file])) }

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
    /// What is handed over when the tile is dragged out. A drag carries one item, so several
    /// files travel by clicking (which copies them all) instead.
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
