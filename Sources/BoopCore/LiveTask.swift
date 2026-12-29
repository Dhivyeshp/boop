import Foundation

/// A command that takes a while, such as a build, shown for as long as it runs.
public struct LiveTask: Equatable, Sendable {
    public let name: String
    /// The shell it runs in. When that is gone, so is the command.
    public let shell: Int32
    public let start: Date

    /// "0:42" or "1:05:09"
    public static func label(from start: Date, to now: Date) -> String {
        let seconds = max(Int(now.timeIntervalSince(start)), 0)
        let tail = String(format: "%02d", seconds % 60)
        return seconds < 3_600 ? "\(seconds / 60):\(tail)" : "\(seconds / 3_600):" + String(format: "%02d", seconds / 60 % 60) + ":\(tail)"
    }

    /// What to paste into Terminal once. After that, writing boop in front of a command shows it in the notch.
    public static let setup = #"""
    cat >> ~/.zshrc <<'BOOP'
    boop() {
      local name=$(printf %.40s "$*" | xxd -p | tr -d '\n') result
      pgrep -xq Boop && open -g "boop://start?shell=$$&name=$name"
      "$@"
      result=$?
      pgrep -xq Boop && open -g "boop://finish?shell=$$&code=$result"
      return $result
    }
    BOOP
    source ~/.zshrc
    """#
}

/// The commands running now, one for each shell.
public struct LiveTasks: Sendable {
    public private(set) var running: [LiveTask] = []

    public init() {}

    public enum Change: Equatable, Sendable {
        case started(LiveTask)
        case finished(LiveTask, worked: Bool)

        public var text: String {
            switch self {
            case let .started(task): return task.name
            case let .finished(task, worked): return "\(worked ? "Done" : "Failed"): \(task.name)"
            }
        }
    }

    /// boop://start?shell=123&name=6e706d and boop://finish?shell=123&code=0
    public mutating func take(_ url: URL, now: Date) -> Change? {
        guard url.scheme?.lowercased() == "boop", let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard let shell = value("shell").flatMap(Int32.init), shell > 1 else { return nil }
        switch url.host?.lowercased() {
        case "start":
            guard let name = value("name").flatMap(Self.words) else { return nil }
            let task = LiveTask(name: name, shell: shell, start: now)
            remove(shell: shell)
            running.append(task)
            return .started(task)
        case "finish":
            guard let code = value("code").flatMap(Int.init), let task = running.first(where: { $0.shell == shell }) else { return nil }
            remove(shell: shell)
            return .finished(task, worked: code == 0)
        default: return nil
        }
    }

    public mutating func remove(shell: Int32) { running.removeAll { $0.shell == shell } }

    /// Written as pairs of hex digits, so that any command survives being part of a link.
    private static func words(_ hex: String) -> String? {
        guard hex.count.isMultiple(of: 2), hex.count <= 400 else { return nil }
        var bytes: [UInt8] = [], rest = Substring(hex)
        while !rest.isEmpty {
            guard let byte = UInt8(rest.prefix(2), radix: 16) else { return nil }
            bytes.append(byte)
            rest = rest.dropFirst(2)
        }
        let words = String(decoding: bytes, as: UTF8.self).components(separatedBy: .whitespacesAndNewlines.union(.controlCharacters)).filter { !$0.isEmpty }
        return words.isEmpty ? nil : words.joined(separator: " ")
    }
}
