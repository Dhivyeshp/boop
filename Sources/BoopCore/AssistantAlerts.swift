import Foundation

/// Something Claude Code has to say, sent by a hook: boop://claude?did=finish
public enum AssistantNews: String, CaseIterable, Sendable {
    case finish, ask, approve

    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == "boop", url.host?.lowercased() == "claude",
              let did = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "did" })?.value else { return nil }
        self.init(rawValue: did)
    }

    public var text: String {
        switch self {
        case .finish: return "Claude is done"
        case .ask: return "Claude has a question"
        case .approve: return "Claude needs your OK"
        }
    }

    /// Someone who is waited for gets longer to notice.
    public var seconds: TimeInterval { self == .finish ? 5 : 10 }

    /// Which of Claude Code's events it comes from, and what narrows that down.
    var hook: (event: String, matcher: String?) {
        switch self {
        case .finish: return ("Stop", nil)
        case .ask: return ("PreToolUse", "AskUserQuestion")
        // Comes once a request has waited for some seconds, so not while you are there to answer.
        case .approve: return ("Notification", "permission_prompt")
        }
    }

    /// Does nothing while Boop is closed, rather than opening it, and never gets in Claude's way.
    var command: String { "pgrep -xq Boop && open -g \"\(Self.mark)?did=\(rawValue)\" || true" }

    static let mark = "boop://claude"
}

/// Adds Boop's hooks to the settings of Claude Code and takes them out again. Everything else in there stays.
public struct AssistantHooks {
    public enum Problem: Error { case notUnderstood }

    private var settings: [String: Any]

    /// Of an empty or missing file, or of what is in it.
    public init(_ data: Data?) throws {
        guard let data, !data.allSatisfy({ [9, 10, 13, 32].contains($0) }) else { settings = [:]; return }
        guard let read = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              read["hooks"] == nil || read["hooks"] is [String: [[String: Any]]] else { throw Problem.notUnderstood }
        settings = read
    }

    private var hooks: [String: [[String: Any]]] { settings["hooks"] as? [String: [[String: Any]]] ?? [:] }

    public var isOn: Bool {
        AssistantNews.allCases.allSatisfy { news in
            hooks[news.hook.event, default: []].contains { group in Self.handlers(of: group).contains { $0["command"] as? String == news.command } }
        }
    }

    public mutating func set(_ on: Bool) {
        var next = hooks
        for (event, groups) in hooks {
            let kept = groups.compactMap { group -> [String: Any]? in
                let handlers = Self.handlers(of: group), others = handlers.filter { !($0["command"] as? String ?? "").contains(AssistantNews.mark) }
                guard others.count < handlers.count else { return group }
                var group = group
                group["hooks"] = others
                return others.isEmpty ? nil : group
            }
            next[event] = kept.isEmpty && !groups.isEmpty ? nil : kept
        }
        if on {
            for news in AssistantNews.allCases {
                var group: [String: Any] = ["hooks": [["type": "command", "command": news.command, "timeout": 5] as [String: Any]]]
                group["matcher"] = news.hook.matcher
                next[news.hook.event, default: []].append(group)
            }
        }
        if next.isEmpty, !hooks.isEmpty { settings["hooks"] = nil } else if !next.isEmpty { settings["hooks"] = next }
    }

    public func written() throws -> Data {
        try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data("\n".utf8)
    }

    private static func handlers(of group: [String: Any]) -> [[String: Any]] { group["hooks"] as? [[String: Any]] ?? [] }
}
