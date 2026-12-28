import Foundation

/// Small nudges while someone is at the Mac: rest your eyes, stand up, drink something.
public struct BreakReminders: Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case eyes, stand, water

        public var minutes: Int { self == .eyes ? 20 : self == .stand ? 50 : 90 }
        public var text: String { self == .eyes ? "Look far away" : self == .stand ? "Stand up a bit" : "Drink some water" }
        public var symbol: String { self == .eyes ? "eye" : self == .stand ? "figure.stand" : "drop.fill" }
    }

    /// Away for this long is a break already.
    public static let awayAfter: TimeInterval = 300

    private var worked: [Kind: TimeInterval] = [:]

    public init() {}

    /// Call regularly. `idle` is how long the keyboard and pointer have been still. Returns at most one nudge.
    public mutating func tick(_ seconds: TimeInterval, idle: TimeInterval, on kinds: Set<Kind>) -> Kind? {
        guard idle < Self.awayAfter else {
            worked = [:]
            return nil
        }
        for kind in Kind.allCases { worked[kind] = kinds.contains(kind) ? worked[kind, default: 0] + seconds : 0 }
        guard let due = Kind.allCases.last(where: { worked[$0, default: 0] >= Double($0.minutes * 60) }) else { return nil }
        worked[due] = 0
        return due
    }
}
