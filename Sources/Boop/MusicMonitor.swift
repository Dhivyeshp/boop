import AppKit
import BoopCore
import SwiftUI

enum AppleScript {
    /// Runs in a separate process: a slow player or an unanswered permission prompt can't freeze the notch.
    static func run(_ source: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", source]
                let output = Pipe()
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                do {
                    try process.run()
                } catch {
                    continuation.resume(returning: nil)
                    return
                }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil)
            }
        }
    }
}

/// Follows Apple Music and Spotify.
///
/// Their broadcasts say when something changed; AppleScript then fills in the
/// position and artwork. If Automation is denied, the broadcast alone still gives the song.
@MainActor
final class MusicMonitor: ObservableObject {
    @Published private(set) var song: NowPlaying?
    @Published private(set) var artwork: NSImage? {
        didSet { tint = artwork?.tint.map { Color($0) } ?? .white }
    }
    @Published private(set) var lyrics: Lyrics?
    private var lyricsTrackID: String?
    /// The accent color of the current cover; white without one.
    @Published private(set) var tint = Color.white
    var onChange: ((NowPlaying?) -> Void)?

    /// The side a new song slides in from.
    private(set) var cameFrom = Edge.trailing
    private var artworkTrackID: String?
    /// Commands go out one after another, so quick clicks arrive in order.
    private var sending: Task<Void, Never>?
    private var sent = 0

    func start() {
        for player in Player.allCases {
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(player.notificationName), object: nil, queue: .main
            ) { [weak self] note in
                let song = NowPlaying(player: player, userInfo: note.userInfo ?? [:], now: Date())
                Task { @MainActor in self?.received(song, from: player) }
            }
            Task { await refresh(player) }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let id = app?.bundleIdentifier
            Task { @MainActor in
                guard let self, let current = self.song, current.player.bundleID == id else { return }
                self.update(nil)
            }
        }
    }

    private func received(_ new: NowPlaying?, from player: Player) {
        guard let new else { // stopped
            if song?.player == player { update(nil) }
            return
        }
        // Pausing one player shouldn't hide the other one that is playing.
        if let song, song.player != player, song.isPlaying, !new.isPlaying { return }
        var filled = new
        filled.keepExtras(of: song)
        update(filled)
        Task { await refresh(player) }
    }

    private func refresh(_ player: Player) async {
        let sentBefore = sent
        // Asking a player that isn't running would launch it.
        guard isRunning(player), let output = await AppleScript.run(player.stateScript),
              let new = NowPlaying(player: player, scriptOutput: output, now: Date()),
              sent == sentBefore else { return } // an answer from before the last click would undo it
        if let song, song.player != player, song.isPlaying { return }
        update(new)
        await loadArtwork(for: new)
    }

    private func isRunning(_ player: Player) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleID).isEmpty
    }

    private func update(_ new: NowPlaying?) {
        if new?.trackID != song?.trackID {
            artwork = nil
            artworkTrackID = nil
            lyrics = nil
        }
        song = new
        findLyrics()
        onChange?(new)
    }

    /// Asks for the words once per song, and only if that is turned on.
    private func findLyrics() {
        guard Settings.showsLyrics, let song, song.isPlaying, lyricsTrackID != song.trackID, song.duration > 0, let url = Lyrics.url(for: song) else { return }
        lyricsTrackID = song.trackID
        lyrics = nil
        Task {
            let found = await Web.get(url).flatMap(Lyrics.parse)
            if self.song?.trackID == song.trackID { lyrics = found }
        }
    }

    private func loadArtwork(for song: NowPlaying) async {
        guard artworkTrackID != song.trackID else { return }
        artworkTrackID = song.trackID
        let data = song.player == .music ? await musicArtwork() : await spotifyArtwork()
        // The song may have changed while loading.
        guard self.song?.trackID == song.trackID else { return }
        artwork = data.flatMap(NSImage.init(data:))
    }

    private func musicArtwork() async -> Data? {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("boop-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        let script = """
        tell application "Music" to set art to raw data of artwork 1 of current track
        set f to open for access (POSIX file "\(file.path)") with write permission
        write art to f
        close access f
        """
        guard await AppleScript.run(script) != nil else { return nil }
        return try? Data(contentsOf: file)
    }

    private func spotifyArtwork() async -> Data? {
        let script = "tell application \"Spotify\" to return artwork url of current track"
        guard let text = await AppleScript.run(script)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: text), url.scheme == "https" else { return nil }
        return try? await URLSession(configuration: .ephemeral).data(from: url).0
    }

    #if DEBUG
    func setSample(_ song: NowPlaying?, artwork: NSImage?, lyrics: Lyrics? = nil) {
        self.lyrics = lyrics
        self.song = song
        self.artwork = artwork
    }
    #endif

    // MARK: Controls

    func playPause() { send("playpause") }
    func next() {
        cameFrom = .trailing
        send("next track")
    }

    func previous() {
        cameFrom = .leading
        send("previous track")
    }

    func seek(to seconds: TimeInterval) {
        song?.position = seconds
        song?.measuredAt = Date()
        send("set player position to \(Int(seconds))")
    }

    func toggleShuffle() {
        guard let player = song?.player, let isOn = song?.isShuffling else { return }
        song?.isShuffling = !isOn
        send(player.shuffleCommand(!isOn))
    }

    func nextRepeatMode() {
        guard let player = song?.player, let mode = song?.repeatMode?.next(for: player) else { return }
        song?.repeatMode = mode
        send(player.repeatCommand(mode))
    }

    func toggleFavorite() {
        guard let player = song?.player, let isOn = song?.isFavorite, let command = player.favoriteCommand(!isOn) else { return }
        song?.isFavorite = !isOn
        send(command)
    }

    func openPlayer() {
        guard let id = song?.player.bundleID, let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Players don't announce it when shuffle or repeat is changed in their own window.
    func catchUp() {
        guard let player = song?.player else { return }
        Task { await refresh(player) }
    }

    private func send(_ command: String) {
        guard let player = song?.player, isRunning(player) else { return }
        sent += 1
        let mine = sent, before = sending
        sending = Task {
            await before?.value
            _ = await AppleScript.run("tell application \"\(player.rawValue)\"\n\(command)\nend tell")
            if sent == mine { await refresh(player) }
        }
    }
}
