import Foundation

/// Reads an answer as it arrives: server-sent events, one line at a time.
///
/// Every `data:` line is a whole JSON object that names its own type, so the other lines can be ignored.
public enum ClaudeStream {
    public enum Event: Equatable, Sendable {
        case text(String)
        case finished
        /// The answer hit a length limit.
        case cutOff
        /// Claude declined, possibly after starting to answer.
        case refused
        case failed(ChatProblem)
    }

    private struct Line: Decodable {
        struct Delta: Decodable {
            let type: String?
            let text: String?
            let stop_reason: String?
        }
        struct Problem: Decodable {
            let type: String
            let message: String
        }
        let type: String
        let delta: Delta?
        let error: Problem?
    }

    /// Returns nil for lines that change nothing, including kinds that don't exist yet.
    public static func event(in line: String) -> Event? {
        guard line.hasPrefix("data:"), let json = try? JSONDecoder().decode(Line.self, from: Data(line.dropFirst(5).utf8)) else { return nil }
        switch json.type {
        case "content_block_delta":
            // Thinking arrives as deltas too, but of another type.
            guard json.delta?.type == "text_delta", let text = json.delta?.text else { return nil }
            return .text(text)
        case "message_delta":
            switch json.delta?.stop_reason {
            case nil: return nil
            case "refusal": return .refused
            case "max_tokens", "model_context_window_exceeded": return .cutOff
            default: return .finished
            }
        case "error":
            switch json.error?.type {
            case "overloaded_error", "api_error", "timeout_error": return .failed(.busy)
            case "rate_limit_error": return .failed(.tooMany)
            default: return .failed(json.error.map { .other($0.message) } ?? .interrupted)
            }
        default: return nil
        }
    }
}
