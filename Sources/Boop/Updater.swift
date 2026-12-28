import AppKit
import BoopCore
import CryptoKit

/// Looks for a newer Boop on GitHub and, when told to, puts it in place of this one.
@MainActor
final class Updater: ObservableObject {
    enum State: Equatable { case idle, checking, upToDate, installing, failed(String) }

    static let repository = "Dhivyeshp/boop"

    @Published private(set) var state = State.idle
    @Published private(set) var release: Release?
    /// Called once for each new version.
    var onFind: ((Release) -> Void)?
    private var timer: Timer?

    static var current: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0" }

    /// Once a day, if that is wanted.
    func start() {
        let timer = Timer(timeInterval: 3_600, repeats: true) { [weak self] _ in Task { @MainActor in self?.checkIfDue() } }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        checkIfDue()
    }

    private func checkIfDue() {
        guard Settings.checksForUpdates, Date().timeIntervalSince1970 - Settings.updateCheckedAt > 86_400 else { return }
        Task { await check() }
    }

    func check() async {
        guard state != .checking, state != .installing else { return }
        state = .checking
        guard let latest = await Self.latest() else { return state = .failed("GitHub couldn't be reached") }
        Settings.updateCheckedAt = Date().timeIntervalSince1970
        guard Release.isNewer(latest.version, than: Self.current) else {
            release = nil
            return state = .upToDate
        }
        let isNews = release != latest
        release = latest
        state = .idle
        if isNews { onFind?(latest) }
    }

    static func latest() async -> Release? {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest"), let data = await Web.get(url) else { return nil }
        return Release(data, repository: repository)
    }

    #if DEBUG
    func setSample(_ version: String) {
        let page = "https://github.com/\(Self.repository)/releases"
        release = Release(Data("""
        {"tag_name":"v\(version)","html_url":"\(page)/tag/v\(version)","draft":false,"prerelease":false,"assets":[{"name":"Boop.zip",
        "browser_download_url":"\(page)/download/v\(version)/Boop.zip","digest":"sha256:\(String(repeating: "0", count: 64))"}]}
        """.utf8), repository: Self.repository)
    }
    #endif

    func install() {
        guard let release, state != .installing else { return }
        let app = Bundle.main.bundleURL
        // Opened straight from the download, macOS runs a copy from a hidden place that can't be replaced.
        guard app.pathExtension == "app", !app.path.contains("/AppTranslocation/"), FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path) else {
            NSWorkspace.shared.open(release.page)
            return
        }
        state = .installing
        Task {
            do {
                let new = try await Self.download(release)
                guard (try? FileManager.default.replaceItemAt(app, withItemAt: new)) != nil else {
                    // macOS can keep apps from being changed, even by themselves.
                    NSWorkspace.shared.open(release.page)
                    throw Problem.replacing
                }
                Self.reopen(app)
            } catch {
                state = .failed((error as? Problem)?.rawValue ?? error.localizedDescription)
            }
        }
    }

    enum Problem: String, Error {
        case download = "The download didn't finish"
        case digest = "The download was not what GitHub published"
        case replacing = "macOS didn't allow it. Download it from the page that just opened"
        case contents = "The download doesn't hold a sound copy of Boop"
    }

    /// Downloads and unpacks a release, and returns the app only if it is exactly what GitHub published.
    static func download(_ release: Release) async throws -> URL {
        guard let (file, response) = try? await URLSession(configuration: .ephemeral).download(from: release.zip),
              (response as? HTTPURLResponse)?.statusCode == 200, let data = try? Data(contentsOf: file) else { throw Problem.download }
        guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == release.digest else { throw Problem.digest }
        let folder = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: Bundle.main.bundleURL, create: true)
        let app = folder.appendingPathComponent("Boop.app")
        guard await Shell.run("/usr/bin/ditto", ["-x", "-k", file.path, folder.path]) != nil,
              let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == "app.boop.Boop", info["CFBundleShortVersionString"] as? String == release.version,
              await Shell.run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path]) != nil else { throw Problem.contents }
        return app
    }

    /// Waits for this Boop to be gone, then opens the new one.
    private static func reopen(_ app: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; open \"$2\"", "sh", "\(ProcessInfo.processInfo.processIdentifier)", app.path]
        guard (try? process.run()) != nil else { return }
        NSApp.terminate(nil)
    }
}

extension Settings {
    @Stored("checksForUpdates") static var checksForUpdates = true
    @Stored("updateCheckedAt") static var updateCheckedAt = 0.0
}
