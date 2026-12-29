import AppKit
import BoopCore
import QuickLookThumbnailing
import QuickLookUI
import SwiftUI

/// Quick Look, AirDrop and the share menu for copied things.
@MainActor
final class ClipSharing: NSObject, QLPreviewPanelDataSource {
    static let shared = ClipSharing()
    private var previewed: [URL] = []

    /// What other apps take. A copied picture has no file of its own, so it gets one for the occasion.
    private func items(of clip: Clip) -> [Any] {
        switch clip.content {
        case let .files(urls): return urls
        case let .text(text): return [clip.link ?? text]
        case let .image(data): return [file(for: data, id: clip.id)].compactMap { $0 }
        }
    }

    /// The files behind it, or none for text.
    func files(of clip: Clip) -> [URL] { if case .text = clip.content { return [] } else { return items(of: clip).compactMap { $0 as? URL } } }

    private func file(for data: Data, id: UUID) -> URL? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Boop-\(id.uuidString)")
        let file = folder.appendingPathComponent("Image.png")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
            return file
        } catch { return nil }
    }

    func canPreview(_ clip: Clip) -> Bool { if case .text = clip.content { return false } else { return true } }

    func preview(_ clip: Clip) {
        previewed = items(of: clip).compactMap { $0 as? URL }
        guard !previewed.isEmpty, let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = self
        panel.reloadData()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { MainActor.assumeIsolated { previewed.count } }
    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        MainActor.assumeIsolated { previewed[index] as NSURL }
    }

    func airDrop(_ clip: Clip) { airDrop(items(of: clip)) }

    /// False if this Mac can't.
    @discardableResult
    func airDrop(_ items: [Any]) -> Bool {
        guard let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: items) else { return false }
        NSApp.activate(ignoringOtherApps: true)
        service.perform(withItems: items)
        return true
    }

    /// The share menu, right where the pointer is.
    func share(_ clip: Clip) {
        guard let view = NSApp.windows.first(where: { $0 is NotchPanel })?.contentView, let window = view.window else { return }
        let point = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        NSSharingServicePicker(items: items(of: clip)).show(relativeTo: CGRect(origin: point, size: CGSize(width: 1, height: 1)), of: view, preferredEdge: .minY)
    }
}

/// The picture Finder would show for a file, or its icon until there is one.
struct FilePreview: View {
    let url: URL
    @State private var picture: NSImage?

    var body: some View {
        Image(nsImage: picture ?? NSWorkspace.shared.icon(forFile: url.path)).resizable().scaledToFit()
            .task(id: url) {
                let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 80, height: 56), scale: 2, representationTypes: .thumbnail)
                picture = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
            }
    }
}

/// Lies over a tile with several files: a click works as usual, and a drag takes all of them along.
struct FilesHandle: NSViewRepresentable {
    let urls: [URL]
    /// Whether they may be dropped on Boop itself.
    var isForBoop = false
    let click: () -> Void

    func makeNSView(context: Context) -> Handle { Handle() }

    func updateNSView(_ view: Handle, context: Context) { (view.urls, view.isForBoop, view.click) = (urls, isForBoop, click) }

    final class Handle: NSView, NSDraggingSource {
        var urls: [URL] = []
        var isForBoop = false
        var click: () -> Void = {}
        private var press: NSPoint?

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { press = event.locationInWindow }

        override func mouseUp(with event: NSEvent) {
            if press != nil { click() }
            press = nil
        }

        override func mouseDragged(with event: NSEvent) {
            guard let press, hypot(event.locationInWindow.x - press.x, event.locationInWindow.y - press.y) > 4 else { return }
            self.press = nil
            let point = convert(event.locationInWindow, from: nil)
            let items = urls.enumerated().map { index, url in
                let item = NSDraggingItem(pasteboardWriter: url as NSURL)
                let shift = CGFloat(min(index, 4)) * 5
                item.setDraggingFrame(CGRect(x: point.x - 20 + shift, y: point.y - 20 - shift, width: 40, height: 40), contents: NSWorkspace.shared.icon(forFile: url.path))
                return item
            }
            beginDraggingSession(with: items, event: event, source: self)
        }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            context == .outsideApplication ? [.copy, .link, .generic] : isForBoop ? .copy : []
        }
    }
}
