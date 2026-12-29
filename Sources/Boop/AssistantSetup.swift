import BoopCore
import Foundation

/// Lets Claude Code tell Boop when it is done or waiting, through the hooks in its own settings file.
enum AssistantSetup {
    enum Problem: LocalizedError {
        case notInstalled, notUnderstood, notWritten

        var errorDescription: String? {
            switch self {
            case .notInstalled: return "Claude Code isn't on this Mac yet. Install it and open it once, then try again."
            case .notUnderstood: return "Boop couldn't make sense of Claude Code's settings file, so it left it alone."
            case .notWritten: return "Boop couldn't save Claude Code's settings file."
            }
        }
    }

    static var folder: URL {
        ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
    }

    /// The file itself, where it is a link to one kept somewhere else.
    private static var file: URL { folder.appendingPathComponent("settings.json").resolvingSymlinksInPath() }

    static var isInstalled: Bool { FileManager.default.fileExists(atPath: folder.path) }
    static var isOn: Bool { (try? read())?.isOn ?? false }

    private static func read() throws -> AssistantHooks {
        guard FileManager.default.fileExists(atPath: file.path) else { return try AssistantHooks(nil) }
        // A file that can't be read must not be taken for an empty one.
        guard let data = try? Data(contentsOf: file), let hooks = try? AssistantHooks(data) else { throw Problem.notUnderstood }
        return hooks
    }

    static func set(_ on: Bool) throws {
        let files = FileManager.default
        guard isInstalled else { throw Problem.notInstalled }
        var hooks = try read()
        guard hooks.isOn != on else { return }
        hooks.set(on)
        let isThere = files.fileExists(atPath: file.path)
        let access = (try? files.attributesOfItem(atPath: file.path))?[.posixPermissions] ?? 0o600
        do {
            if on, isThere {
                let copy = folder.appendingPathComponent("settings.before-boop.json")
                try? files.removeItem(at: copy)
                try files.copyItem(at: file, to: copy)
            }
            try hooks.written().write(to: file, options: .atomic)
            try files.setAttributes([.posixPermissions: access], ofItemAtPath: file.path)
        } catch { throw Problem.notWritten }
    }
}

/// Behind the switch for it, in the settings and in the tour.
@MainActor
final class AssistantSwitch: ObservableObject {
    static let detail = "Adds three hooks to Claude Code's settings file, and keeps a copy of how it was. Nothing is sent to Claude."

    @Published private(set) var isOn = AssistantSetup.isOn
    @Published private(set) var problem: String?

    func set(_ on: Bool) {
        problem = nil
        do { try AssistantSetup.set(on) } catch { problem = error.localizedDescription }
        isOn = AssistantSetup.isOn
    }
}
