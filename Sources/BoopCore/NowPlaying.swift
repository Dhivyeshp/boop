import Foundation

public enum Player: String, CaseIterable, Sendable {
    case music = "Music"
    case spotify = "Spotify"

    public var bundleID: String {
        self == .music ? "com.apple.Music" : "com.spotify.client"
    }

    /// Broadcast by the player on every play, pause and track change.
    public var notificationName: String {
        self == .music ? "com.apple.Music.playerInfo" : "com.spotify.client.PlaybackStateChanged"
    }

    /// Asks for everything the panel shows, one value per line.
    public var stateScript: String {
        """
        tell application "\(rawValue)"
            set t to current track
            set s to player state as text
            set out to s & linefeed & (name of t) & linefeed & (artist of t) & linefeed & (album of t)
            return out & linefeed & (duration of t) & linefeed & (player position)
        end tell
        """
    }
}

public struct NowPlaying: Equatable, Sendable {
    public var player: Player
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var isPlaying: Bool
    /// Position at `measuredAt`.
    public var position: TimeInterval
    public var measuredAt: Date

    /// Changes when the song does, not when it is paused or scrubbed.
    public var trackID: String { [player.rawValue, title, artist, album].joined(separator: "\u{1F}") }

    /// Parses the output of `Player.stateScript`.
    public init?(player: Player, scriptOutput: String, now: Date) {
        let lines = scriptOutput.components(separatedBy: "\n")
        guard lines.count >= 6, !lines[1].isEmpty else { return nil }
        self.player = player
        isPlaying = lines[0] == "playing"
        title = lines[1]
        artist = lines[2]
        album = lines[3]
        let length = Self.number(lines[4])
        duration = player == .spotify ? length / 1000 : length // Spotify answers in milliseconds
        position = Self.number(lines[5])
        measuredAt = now
    }

    /// Parses the player's broadcast, which needs no permission.
    public init?(player: Player, userInfo: [AnyHashable: Any], now: Date) {
        guard let name = userInfo["Name"] as? String, !name.isEmpty else { return nil }
        self.player = player
        title = name
        artist = userInfo["Artist"] as? String ?? ""
        album = userInfo["Album"] as? String ?? ""
        isPlaying = userInfo["Player State"] as? String == "Playing"
        let length = userInfo[player == .music ? "Total Time" : "Duration"] as? NSNumber
        duration = (length?.doubleValue ?? 0) / 1000 // both are milliseconds here
        position = (userInfo["Playback Position"] as? NSNumber)?.doubleValue ?? 0
        measuredAt = now
    }

    public func elapsed(at now: Date) -> TimeInterval {
        let raw = isPlaying ? position + now.timeIntervalSince(measuredAt) : position
        return duration > 0 ? min(max(raw, 0), duration) : max(raw, 0)
    }

    public static func clock(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "0:00" }
        let total = Int(max(seconds, 0))
        let (h, m, s) = (total / 3600, total / 60 % 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// AppleScript writes decimals the way the Mac's region does, so "12,5" is valid.
    static func number(_ text: String) -> Double {
        Double(text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")) ?? 0
    }
}
