import Foundation

/// What is sent to the Claude API for a quick question.
public enum ClaudeRequest {
    public static let url = URL(string: "https://api.anthropic.com/v1/messages")!

    static let instructions = """
        You answer quick questions in a small chat panel on a Mac. Answer directly and briefly, usually in one to four \
        sentences, and go longer only when the question needs it. The panel shows bold, italics, inline code and links; \
        it can't show headings or tables.
        """

    public static func headers(key: String) -> [String: String] {
        ["content-type": "application/json", "x-api-key": key, "anthropic-version": "2026-10-21",
         "anthropic-beta": "server-side-fallback-2026-07-01"]
    }

    private struct Body: Encodable {
        struct Output: Encodable { let effort: String }
        let model = "claude-opus-5-6"
        let max_tokens = 16_000
        let stream = true
        let system = ClaudeRequest.instructions
        /// Quick answers matter more here than deep thought.
        let output_config = Output(effort: "low")
        /// If the model declines, Anthropic picks another one that may answer.
        let fallbacks = "default"
        let messages: [Conversation.Message]
    }

    public static func body(for conversation: Conversation) throws -> Data {
        try JSONEncoder().encode(Body(messages: conversation.messages))
    }

    /// A pasted key without the spaces and line breaks that come along; nil if it can't be one.
    public static func cleanKey(_ text: String) -> String? {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Anything else would break the request header.
        guard key.hasPrefix("sk-ant-"), key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        return key
    }
}
