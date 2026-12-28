import Foundation

/// Something another app or a script wants shown: boop://show?text=Build+done&symbol=hammer.fill&seconds=5
public struct OutsideNotice: Equatable, Sendable {
    public static let longestText = 60

    public let text: String
    public let symbol: String
    public let seconds: TimeInterval

    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == "boop", url.host?.lowercased() == "show",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value?.replacingOccurrences(of: "+", with: " ") }
        let words = (value("text") ?? "").components(separatedBy: .whitespacesAndNewlines.union(.controlCharacters)).filter { !$0.isEmpty }
        guard !words.isEmpty else { return nil }
        text = String(words.joined(separator: " ").prefix(Self.longestText))
        symbol = value("symbol").flatMap { $0.isEmpty ? nil : $0 } ?? "bell.fill"
        seconds = min(max(value("seconds").flatMap(Double.init) ?? 4, 1), 30)
    }
}
