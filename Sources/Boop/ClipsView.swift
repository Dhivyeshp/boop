import BoopCore
import ImageIO
import SwiftUI

/// The strip of recently copied things.
struct ClipsView: View {
    @ObservedObject var clipboard: ClipboardMonitor
    let turnOn: () -> Void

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
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(clipboard.history.clips) { clip in
                        ClipTile(clip: clip, copy: { clipboard.copy(clip) }, remove: { clipboard.remove(clip) })
                    }
                }
            }
        }
    }
}

private struct ClipTile: View {
    let clip: Clip
    let copy: () -> Void
    let remove: () -> Void
    @State private var isHovered = false
    @State private var wasCopied = false

    var body: some View {
        content
            .frame(width: 88, height: 88)
            .background(GlassPane(shape: RoundedRectangle(cornerRadius: 12, style: .continuous), strength: isHovered ? 1.4 : 0.9))
            .overlay {
                if wasCopied {
                    ZStack {
                        Color.black.opacity(0.65)
                        Label("Copied", systemImage: "checkmark").font(.system(size: 11, weight: .semibold))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(isHovered ? 0.3 : 0)))
            .scaleEffect(isHovered ? 1.03 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
            .contentShape(Rectangle())
            .onTapGesture {
                copy()
                wasCopied = true
                Task {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    wasCopied = false
                }
            }
            .onDrag { clip.dragItem }
            .overlay(alignment: .topTrailing) {
                if isHovered && !wasCopied {
                    Button(action: remove) {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 14)).padding(4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove")
                }
            }
            .onHover { isHovered = $0 }
            .help(clip.title)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Copy \(clip.title)")
    }

    @ViewBuilder private var content: some View {
        switch clip.content {
        case let .files(urls):
            VStack(spacing: 4) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: urls[0].path)).resizable().frame(width: 44, height: 44)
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
