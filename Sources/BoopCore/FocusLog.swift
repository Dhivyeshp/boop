import Foundation

/// The rounds of focus that were finished, which Boop grows with.
public struct FocusLog: Codable, Equatable, Sendable {
    public private(set) var rounds = 0
    /// Days in a row up to `last`.
    private var streak = 0
    public private(set) var longestStreak = 0
    /// A day such as 2026-12-29, so that travelling doesn't change which one it was.
    private var last: String?

    public init() {}

    /// Counts a round and returns what it earned.
    public mutating func finishRound(at now: Date, in calendar: Calendar = .current) -> [Outfit.Extra] {
        let before = self
        let today = Self.day(now, calendar)
        if last != today {
            streak = isYesterday(at: now, calendar) ? streak + 1 : 1
            last = today
        }
        rounds += 1
        longestStreak = max(longestStreak, streak)
        return Outfit.Extra.allCases.filter { has($0) && !before.has($0) }
    }

    /// Days in a row. Today still counts as open until it is over.
    public func streak(at now: Date, in calendar: Calendar = .current) -> Int {
        last == Self.day(now, calendar) || isYesterday(at: now, calendar) ? streak : 0
    }

    private func isYesterday(at now: Date, _ calendar: Calendar) -> Bool {
        calendar.date(byAdding: .day, value: -1, to: now).map { last == Self.day($0, calendar) } ?? false
    }

    private static func day(_ date: Date, _ calendar: Calendar) -> String {
        var days = Calendar(identifier: .gregorian)
        days.timeZone = calendar.timeZone
        let parts = days.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: Levels

    /// Rounds needed for level 2, 3 and so on; after that, each level takes another 25.
    private static let steps = [1, 4, 10, 20, 35, 50]

    public var level: Int {
        let last = Self.steps.last!
        return 1 + Self.steps.filter { rounds >= $0 }.count + max(rounds - last, 0) / 25
    }

    /// "Level 3, 2 days in a row"
    public func summary(at now: Date, in calendar: Calendar = .current) -> String {
        let days = streak(at: now, in: calendar)
        return "Level \(level)" + (days > 1 ? ", \(days) days in a row" : "")
    }

    // MARK: Things to wear

    public func has(_ extra: Outfit.Extra) -> Bool {
        switch extra.price {
        case .nothing: return true
        case let .rounds(count): return rounds >= count
        case let .days(count): return longestStreak >= count
        }
    }

    public var wardrobe: [Outfit.Extra] { Outfit.Extra.allCases.filter(has) }

    /// What is still to be had, the cheapest first.
    public var toEarn: [Outfit.Extra] { Outfit.Extra.allCases.filter { !has($0) } }

    /// "3 more rounds of focus"
    public func missing(for extra: Outfit.Extra) -> String? {
        guard !has(extra) else { return nil }
        switch extra.price {
        case .nothing: return nil
        case let .rounds(count): return "\(count - rounds) more \(count - rounds == 1 ? "round" : "rounds") of focus"
        case let .days(count): return "focus \(count) days in a row"
        }
    }
}

extension Outfit.Extra {
    enum Price { case nothing, rounds(Int), days(Int) }

    var price: Price {
        switch self {
        case .none, .bow, .partyHat, .crown, .glasses, .headphones: return .nothing
        case .flower: return .rounds(1)
        case .beanie: return .rounds(4)
        case .halo: return .days(3)
        case .bowTie: return .rounds(10)
        case .wizardHat: return .rounds(20)
        case .topHat: return .rounds(35)
        }
    }

    /// The one it looks best in.
    public var bestColor: Tint {
        switch self {
        case .flower: return Tint(hex: "#FF8FB1")!
        case .beanie: return Tint(hex: "#3B82F6")!
        case .halo: return Tint(hex: "#F5B921")!
        case .wizardHat: return Tint(hex: "#5C339E")!
        case .topHat: return Tint(hex: "#2B2B33")!
        default: return Outfit.usualExtra
        }
    }
}
