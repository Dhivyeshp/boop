import Foundation

/// A link that opens Claude in the browser with a question already typed in.
public enum ClaudeLink {
    /// Returns nil if there is nothing to ask.
    public static func url(asking text: String) -> URL? {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Only plain letters and digits stay as they are: a "+" or "&" in the question must not change its meaning.
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard !question.isEmpty, let query = question.addingPercentEncoding(withAllowedCharacters: plain) else { return nil }
        return URL(string: "https://claude.ai/new?q=\(query)")
    }
}
