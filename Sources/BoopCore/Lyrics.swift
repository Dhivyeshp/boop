import Foundation

/// The words of a song, each line with the moment it is sung.
public struct Lyrics: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public let time: TimeInterval
        public let text: String
    }

    public let lines: [Line]

    /// Reads the usual format, "[01:02.50] Words". A line may be sung more than once.
    public init?(_ text: String) {
        var lines: [Line] = []
        for row in text.split(whereSeparator: \.isNewline) {
            var rest = Substring(row), times: [TimeInterval] = []
            while rest.hasPrefix("["), let end = rest.firstIndex(of: "]") {
                let parts = rest[rest.index(after: rest.startIndex)..<end].split(separator: ":")
                if parts.count == 2, let minutes = Double(parts[0]), let seconds = Double(parts[1]) { times.append(minutes * 60 + seconds) }
                rest = rest[rest.index(after: end)...]
            }
            let words = rest.trimmingCharacters(in: .whitespaces)
            lines += times.map { Line(time: $0, text: words) }
        }
        guard !lines.isEmpty else { return nil }
        self.lines = lines.sorted { $0.time < $1.time }
    }

    /// The line being sung; nil before the first and in the breaks between.
    public func line(at time: TimeInterval) -> String? {
        guard let line = lines.last(where: { $0.time <= time }), !line.text.isEmpty else { return nil }
        return line.text
    }

    /// Where to ask, at lrclib.net.
    public static func url(for song: NowPlaying) -> URL? {
        var parts = URLComponents(string: "https://lrclib.net/api/get")
        parts?.queryItems = [URLQueryItem(name: "track_name", value: song.title), URLQueryItem(name: "artist_name", value: song.artist),
                             URLQueryItem(name: "duration", value: "\(Int(song.duration))")]
        // A plus sign would arrive as a space.
        let query = parts?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        parts?.percentEncodedQuery = query
        return song.title.isEmpty || song.artist.isEmpty ? nil : parts?.url
    }

    public static func parse(_ answer: Data) -> Lyrics? {
        struct Answer: Decodable { let syncedLyrics: String? }
        return (try? JSONDecoder().decode(Answer.self, from: answer))?.syncedLyrics.flatMap(Lyrics.init)
    }
}
