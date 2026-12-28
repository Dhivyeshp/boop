import Foundation

/// Finds the link to a video call in whatever an invitation has it in.
public enum MeetingLink {
    private static let places: [(host: String, path: String)] = [
        ("zoom.us", "/j/"), ("zoom.us", "/my/"), ("zoom.us", "/w/"), ("zoomgov.com", "/j/"), ("meet.google.com", "/"),
        ("teams.microsoft.com", "/l/meetup-join"), ("teams.microsoft.com", "/meet/"), ("teams.live.com", "/meet/"),
        ("webex.com", "/"), ("facetime.apple.com", "/join"), ("whereby.com", "/"), ("meet.jit.si", "/"), ("around.co", "/r/"),
        ("chime.aws", "/"), ("gotomeeting.com", "/join/"), ("app.slack.com", "/huddle/"), ("discord.gg", "/"),
    ]

    public static func isMeeting(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(), url.path.count > 1 else { return false }
        return places.contains { (host == $0.host || host.hasSuffix("." + $0.host)) && url.path.hasPrefix($0.path) }
    }

    /// The first call mentioned, looking through the texts in the order given.
    public static func find(in texts: [String?]) -> URL? {
        for text in texts.compactMap({ $0 }) {
            for piece in text.components(separatedBy: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "<>\"'()[]"))) {
                guard let start = piece.range(of: "https://", options: .caseInsensitive) else { continue }
                let link = piece[start.lowerBound...].replacingOccurrences(of: "&amp;", with: "&").trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!"))
                if let url = URL(string: link), isMeeting(url) { return url }
            }
        }
        return nil
    }
}
