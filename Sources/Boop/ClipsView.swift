import BoopCore
import ImageIO
import SwiftUI

/// The strip of recently copied things.
struct ClipsView: View {
    @ObservedObject var clipboard: ClipboardMonitor
    let turnOn: () -> Void
    /// Starts a question with a piece of text, or puts it in the open note.
    let ask: (String) -> Void
    let note: (String) -> Void
    @FocusState private var isTyping: Bool

    var body: some View {
        if !clipboard.isOn && clipboard.history.clips.isEmpty {
            VStack(spacing: 8) {
                Text("Drop files here, or also keep the last \(ClipHistory.limit)\nthings you copy until Boop quits.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button(action: turnOn) {
                    Text("Turn On").foregroundStyle(.black).padding(.horizontal, 14).padding(.vertical, 5)
                        .background(Capsule().fill(.white))
                }
                .buttonStyle(.plain)
            }
            .font(.system(size: 11, weight: .medium))
        } else if clipboard.history.clips.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "doc.on.clipboard").font(.system(size: 22))
                Text("Copy something or drop files here").font(.system(size: 11))
            }
            .foregroundStyle(.secondary)
        } else {
            HStack(spacing: 10) {
                sidebar
                if clipboard.found.isEmpty {
                    Text("Nothing like that was copied").font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(clipboard.found) { clip in
                                ClipTile(clip: clip, clipboard: clipboard, ask: ask, note: note)
                            }
                        }
                    }
                }
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if clipboard.isSearching {
                TextField("Search", text: $clipboard.search)
                    .textFieldStyle(.plain).font(.system(size: 12)).focused($isTyping)
                    .padding(.horizontal, 9).frame(width: 118, height: 28)
                    .background(GlassPane(shape: Capsule(), strength: 0.8))
                    .onAppear { isTyping = true }
            }
            button(clipboard.isSearching ? "xmark" : "magnifyingglass", clipboard.isSearching ? "Stop searching" : "Search") { clipboard.isSearching.toggle() }
            if !clipboard.isSearching { button("trash", "Clear all but the pinned ones", clipboard.clear) }
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }
            .buttonStyle(RoundButtonStyle(size: 28)).help(label).accessibilityLabel(label)
    }
}

private struct ClipTile: View {
    let clip: Clip
    @ObservedObject var clipboard: ClipboardMonitor
    let ask: (String) -> Void
    let note: (String) -> Void
    @State private var isHovered = false
    @State private var wasCopied = false

    var body: some View {
        content
            .frame(width: 88, height: 88)
            .background(GlassPane(shape: RoundedRectangle(cornerRadius: 12, style: .continuous), strength: isHovered ? 1.4 : 0.9))
            .overlay {
                if wasCopied || isWorking || result != nil {
                    ZStack {
                        Color.black.opacity(0.65)
                        if isWorking {
                            ProgressView().controlSize(.small)
                        } else if let result {
                            Text(result).font(.system(size: 11, weight: .semibold)).multilineTextAlignment(.center).padding(6)
                        } else {
                            Label("Copied", systemImage: "checkmark").font(.system(size: 11, weight: .semibold))
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(isHovered ? 0.3 : 0)))
            .scaleEffect(isHovered ? 1.03 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
            .contentShape(Rectangle())
            .onTapGesture(perform: copy)
            .onDrag { clip.dragItem }
            .overlay { if case let .files(urls) = clip.content, urls.count > 1 { FilesHandle(urls: urls, click: copy) } }
            .overlay(alignment: .topTrailing) {
                if isHovered && !wasCopied {
                    Button { clipboard.remove(clip) } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 14)).padding(4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove")
                }
            }
            .overlay(alignment: .topLeading) {
                if clip.isPinned || (isHovered && !wasCopied) {
                    Button { clipboard.togglePin(clip) } label: {
                        Image(systemName: clip.isPinned ? "pin.fill" : "pin").font(.system(size: 10, weight: .semibold))
                            .frame(width: 18, height: 18).background(Circle().fill(.black.opacity(0.55))).padding(4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(clip.isPinned ? "Let go" : "Keep in front")
                    .accessibilityLabel(clip.isPinned ? "Unpin" : "Pin")
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !clip.isText, !isWorking, result == nil {
                    Menu {
                        Button("AirDrop") { ClipSharing.shared.airDrop(clip) }
                        fixButtons
                    } label: { Image(systemName: "ellipsis").font(.system(size: 10, weight: .semibold)) }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                        .frame(width: 20, height: 20).background(Circle().fill(.black.opacity(0.55))).padding(4)
                        .opacity(isHovered ? 1 : 0)
                        .help("AirDrop, shrink, convert or zip").accessibilityLabel("AirDrop, shrink, convert or zip")
                }
            }
            .onHover { isHovered = $0 }
            .contextMenu { menu }
            .help(clip.title)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Copy \(clip.title)")
            .accessibilityValue(clip.isPinned ? "Pinned" : "")
            .accessibilityAction(named: clip.isPinned ? "Unpin" : "Pin") { clipboard.togglePin(clip) }
            .accessibilityAction(named: "Remove") { clipboard.remove(clip) }
            .accessibilityActions { fixButtons }
    }

    private var isWorking: Bool { clipboard.working.contains(clip.id) }
    private var result: String? { clipboard.results[clip.id] }
    private var fixes: [FileFix] { clipboard.fixes(for: clip) }

    private var fixButtons: some View {
        ForEach(fixes, id: \.self) { fix in Button(fix.title) { clipboard.run(fix, on: clip) } }
    }

    private func copy() {
        clipboard.copy(clip)
        wasCopied = true
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            wasCopied = false
        }
    }

    @ViewBuilder private var menu: some View {
        Button(clip.isPinned ? "Unpin" : "Pin") { clipboard.togglePin(clip) }
        if ClipSharing.shared.canPreview(clip) { Button("Quick Look") { ClipSharing.shared.preview(clip) } }
        Button("AirDrop") { ClipSharing.shared.airDrop(clip) }
        Button("Share…") { ClipSharing.shared.share(clip) }
        if !fixes.isEmpty {
            Divider()
            fixButtons
            Divider()
        }
        if case let .text(text) = clip.content {
            Divider()
            if let link = clip.link { Button("Open Link") { NSWorkspace.shared.open(link) } }
            Button("Add to Note") { note(text) }
            Button("Ask Claude About It") { ask(text) }
        }
        if case let .files(urls) = clip.content, urls.count > 1 { Button("Split Up") { clipboard.split(clip) } }
        if case let .files(urls) = clip.content { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(urls) } }
        Divider()
        Button("Remove") { clipboard.remove(clip) }
    }

    @ViewBuilder private var content: some View {
        switch clip.content {
        case let .files(urls):
            VStack(spacing: 4) {
                FilePreview(url: urls[0]).frame(width: 70, height: 48)
                Text(clip.title).font(.system(size: 9, weight: .medium)).lineLimit(1).truncationMode(.middle)
            }
            .padding(6)
        case .text where clip.link != nil:
            VStack(spacing: 8) {
                Image(systemName: "link").font(.system(size: 20))
                Text(clip.title).font(.system(size: 9, weight: .medium)).lineLimit(2).multilineTextAlignment(.center)
            }
            .padding(6)
        case .text:
            Text(clip.title).font(.system(size: 10)).lineLimit(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(8)
        case let .image(data):
            if let image = Thumbnails.image(for: clip.id, data: data) {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "photo").font(.system(size: 22))
            }
        }
    }
}

/// Small versions of copied images, so a large screenshot isn't decoded on every redraw.
@MainActor
private enum Thumbnails {
    private static let cache: NSCache<NSUUID, NSImage> = {
        let cache = NSCache<NSUUID, NSImage>()
        cache.countLimit = ClipHistory.limit
        return cache
    }()

    static func image(for id: UUID, data: Data) -> NSImage? {
        if let known = cache.object(forKey: id as NSUUID) { return known }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 320] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let image = NSImage(cgImage: small, size: .zero)
        cache.setObject(image, forKey: id as NSUUID)
        return image
    }
}
