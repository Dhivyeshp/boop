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
    }

    private static func save(_ model: NotchModel, as name: String, in folder: URL) {
        let size = NotchGeometry.expandedSize
        let renderer = ImageRenderer(content: NotchView(model: model)
            .frame(width: size.width, height: size.height)
            .background(Color(red: 0.55, green: 0.65, blue: 0.85)))
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            print("Could not draw \(name)")
            return
        }
        try? png.write(to: folder.appendingPathComponent(name + ".png"))
    }
}
#endif
