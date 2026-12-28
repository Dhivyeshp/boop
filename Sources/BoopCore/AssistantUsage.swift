import Foundation

/// How much a coding assistant did, added up from the logs it keeps on this Mac.
public struct AssistantUsage: Equatable, Sendable {
    public private(set) var tokens = 0
    public private(set) var replies = 0
    private var seen: Set<String> = []

    public init() {}

    /// One line of a log. A reply is logged more than once while it grows, but counts once.
    public mutating func add(line: Substring, since start: Date) {
        struct Entry: Decodable {
            struct Message: Decodable {
                struct Usage: Decodable { let input_tokens: Int?, output_tokens: Int?, cache_creation_input_tokens: Int? }
                let id: String?, usage: Usage?
            }
            let timestamp: String?, message: Message?
        }
        // Cheap to check first: most lines are not replies.
        guard line.contains("\"usage\""), let entry = try? JSONDecoder().decode(Entry.self, from: Data(line.utf8)),
              let usage = entry.message?.usage, let id = entry.message?.id, !seen.contains(id),
              let time = entry.timestamp.flatMap(Self.date), time >= start else { return }
        seen.insert(id)
        replies += 1
        tokens += (usage.input_tokens ?? 0) + (usage.output_tokens ?? 0) + (usage.cache_creation_input_tokens ?? 0)
    }

    private static func date(_ text: String) -> Date? {
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = format.date(from: text) { return date }
        format.formatOptions = [.withInternetDateTime]
        return format.date(from: text)
    }

    public static func short(_ count: Int) -> String {
        if count < 1_000 { return "\(count)" }
        return count < 999_500 ? "\(Int((Double(count) / 1_000).rounded()))K" : String(format: "%.1fM", Double(count) / 1_000_000)
    }
}
