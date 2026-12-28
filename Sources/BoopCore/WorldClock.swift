import Foundation

/// The time somewhere else.
public struct WorldClock: Identifiable, Equatable, Sendable {
    public let zone: TimeZone
    public let city: String
    /// The zone, followed by the city when the zone isn't named after it: "America/Chicago#Dallas".
    public let id: String

    public init?(_ id: String) {
        let parts = id.split(separator: "#", maxSplits: 1).map(String.init)
        guard let name = parts.first, name.contains("/"), let zone = TimeZone(identifier: name) else { return nil }
        self.zone = zone
        self.id = id
        // "America/Argentina/Buenos_Aires" becomes "Buenos Aires".
        city = parts.count > 1 ? parts[1] : (name.split(separator: "/").last.map(String.init) ?? "").replacingOccurrences(of: "_", with: " ")
    }

    /// "Tomorrow, +9 h"; just "Same time" when it is.
    public func difference(from home: TimeZone, at now: Date) -> String {
        let minutes = (zone.secondsFromGMT(for: now) - home.secondsFromGMT(for: now)) / 60
        guard minutes != 0 else { return "Same time" }
        let size = abs(minutes)
        let amount = size % 60 == 0 ? "\(size / 60)" : String(format: "%d:%02d", size / 60, size % 60)
        func day(_ zone: TimeZone) -> Int { Int(((now.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: now))) / 86_400).rounded(.down)) }
        let days = day(zone) - day(home)
        return (days > 0 ? "Tomorrow, " : days < 0 ? "Yesterday, " : "") + (minutes > 0 ? "+" : "-") + amount + " h"
    }

    private static let known: [WorldClock] = {
        let zones = TimeZone.knownTimeZoneIdentifiers.compactMap(WorldClock.init), named = Set(zones.map(\.city))
        // Systems differ in which zones they list, such as Montreal's.
        return zones + Cities.all.filter { !named.contains($0.name) }.compactMap { WorldClock($0.zone + "#" + $0.name) }
    }()

    /// Cities with a word in their name that starts with what was typed.
    public static func search(_ text: String, limit: Int = 6) -> [WorldClock] {
        func plain(_ text: String) -> String { text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
        let wanted = plain(text.trimmingCharacters(in: .whitespaces))
        guard !wanted.isEmpty else { return [] }
        let byCity = known.filter { plain($0.city).hasPrefix(wanted) }
        let rest = known.filter { !plain($0.city).hasPrefix(wanted) && plain($0.city).contains(" " + wanted) }
        return Array((byCity + rest).prefix(limit))
    }
}
