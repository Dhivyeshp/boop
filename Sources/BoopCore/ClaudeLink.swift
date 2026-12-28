import Foundation

/// A link that opens Claude with a question already typed in.
public enum ClaudeLink {
    public enum Place: Sendable { case app, browser }

    /// Returns nil if there is nothing to ask.
    public static func url(asking text: String, in place: Place) -> URL? {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Only plain letters and digits stay as they are: a "+" or "&" in the question must not change its meaning.
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard !question.isEmpty, let query = question.addingPercentEncoding(withAllowedCharacters: plain) else { return nil }
        return URL(string: "\(place == .app ? "claude" : "https")://claude.ai/new?q=\(query)")
    }
}
