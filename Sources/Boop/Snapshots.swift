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
        let closed: [(String, Activity)] = [
            ("closed-idle", .none), ("closed-music", .music), ("closed-charging", .charging(percent: 82)),
            ("closed-volume", .volume(level: 0.6, muted: false)), ("closed-brightness", .brightness(level: 0.4)),
            ("closed-headphones", .headphones(name: "AirPods Pro")),
        ]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, activity) in closed {
            save(.sample(activity: activity, song: song), as: name, in: folder)
        }
        for (name, model) in [("open-empty", NotchModel.sample()), ("open-music", .sample(song: song)),
                              ("open-event", .sample(song: song, event: event))] {
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        let clips: [Clip.Content] = [
            .files([URL(fileURLWithPath: "/System/Applications/Calculator.app")]), .image(samplePicture()),
            .text("Remember to bring the charger and the blue notebook on Friday"),
            .text("https://example.com/page"), .files([URL(fileURLWithPath: "/etc/hosts"), URL(fileURLWithPath: "/etc/shells")]),
        ]
        for (name, contents) in [("clips-off", nil), ("clips-empty", []), ("clips", clips)] as [(String, [Clip.Content]?)] {
            let model = NotchModel.sample(song: song)
            if let contents { model.clipboard.setSample(contents) }
            model.page = .clips
            model.isExpanded = true
            save(model, as: name, in: folder)
        }
        let dropping = NotchModel.sample(song: song)
        dropping.page = .clips
        dropping.isExpanded = true
        dropping.isDropTarget = true
        save(dropping, as: "clips-drop", in: folder)
    }

    private static func samplePicture() -> Data {
        let image = NSImage(size: CGSize(width: 300, height: 200), flipped: false) { rect in
            NSGradient(starting: .systemOrange, ending: .systemPurple)?.draw(in: rect, angle: 60)
            return true
        }
        return image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?
            .representation(using: .png, properties: [:]) ?? Data()
    }

    private static func save(_ model: NotchModel, as name: String, in folder: URL) {
        let size = NotchGeometry.expandedSize
        // A real window rather than ImageRenderer, which leaves scroll views blank.
        let view = NSHostingView(rootView: NotchView(model: model)
            .frame(width: size.width, height: size.height)
            .background(Color(red: 0.55, green: 0.65, blue: 0.85)))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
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
