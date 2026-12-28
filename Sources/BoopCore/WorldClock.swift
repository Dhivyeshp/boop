import Foundation

/// The time somewhere else.
public struct WorldClock: Identifiable, Equatable, Sendable {
    public let zone: TimeZone
    public var id: String { zone.identifier }

    public init?(_ identifier: String) {
        guard let zone = TimeZone(identifier: identifier), identifier.contains("/") else { return nil }
        self.zone = zone
    }

    /// "America/Argentina/Buenos_Aires" becomes "Buenos Aires".
    public var city: String {
        (zone.identifier.split(separator: "/").last.map(String.init) ?? "").replacingOccurrences(of: "_", with: " ")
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

    /// Cities whose name, or region, starts a word with what was typed.
    public static func search(_ text: String, limit: Int = 6) -> [WorldClock] {
        let wanted = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !wanted.isEmpty else { return [] }
        let all = TimeZone.knownTimeZoneIdentifiers.compactMap(WorldClock.init)
        let byCity = all.filter { $0.city.lowercased().hasPrefix(wanted) }
        let rest = all.filter { !$0.city.lowercased().hasPrefix(wanted) && $0.city.lowercased().contains(" " + wanted) }
        return Array((byCity + rest).prefix(limit))
    }
}
