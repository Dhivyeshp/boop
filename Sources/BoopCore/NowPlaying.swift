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
            set out to out & linefeed & (duration of t) & linefeed & (player position)
            set {mixed, again, liked} to {"", "", ""}
            \(self == .music ? """
            try
                set mixed to shuffle enabled as text
                set again to song repeat as text
            end try
            try
                set liked to favorited of t as text
            on error -- its name before macOS 14
                try
                    set liked to loved of t as text
                end try
            end try
            """ : """
            try
                set mixed to shuffling as text
                set again to repeating as text
            end try
            """)
            return out & linefeed & mixed & linefeed & again & linefeed & liked
        end tell
        """
    }

    // What to tell the player, inside its `tell` block.

    public func shuffleCommand(_ on: Bool) -> String {
        "set \(self == .music ? "shuffle enabled" : "shuffling") to \(on)"
    }

    public func repeatCommand(_ mode: RepeatMode) -> String {
        self == .music ? "set song repeat to \(mode.rawValue)" : "set repeating to \(mode != .off)"
    }

    /// Only Music lets other apps do this.
    public func favoriteCommand(_ on: Bool) -> String? {
        guard self == .music else { return nil }
        return """
        try
            set favorited of current track to \(on)
        on error
            set loved of current track to \(on)
        end try
        """
    }
}

public enum RepeatMode: String, Sendable {
    case off, all, one

    /// What the next click brings. Spotify can't be asked to repeat one song.
    public func next(for player: Player) -> RepeatMode {
        switch self {
        case .off: return .all
        case .all: return player == .music ? .one : .off
        case .one: return .off
        }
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
    // Nil when the player doesn't say, and then there is no button for it.
    public var isShuffling: Bool?
    public var repeatMode: RepeatMode?
    public var isFavorite: Bool?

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
        let extras = (lines.dropFirst(6) + ["", "", ""]).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        isShuffling = Bool(extras[0])
        repeatMode = RepeatMode(rawValue: extras[1]) ?? Bool(extras[1]).map { $0 ? .all : .off }
        isFavorite = Bool(extras[2])
    }

    /// The broadcasts leave these out, so they stay as they were until the player is asked.
    public mutating func keepExtras(of old: NowPlaying?) {
        guard let old, old.player == player else { return }
        isShuffling = isShuffling ?? old.isShuffling
        repeatMode = repeatMode ?? old.repeatMode
        if old.trackID == trackID { isFavorite = isFavorite ?? old.isFavorite }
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
