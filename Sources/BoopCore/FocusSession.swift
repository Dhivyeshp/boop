import Foundation

/// Rounds of work with breaks between them, and a longer break after the last one.
public struct FocusSession: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case work, rest, longRest }

    public struct Plan: Codable, Equatable, Sendable {
        public var work: Int
        public var rest: Int
        public var longRest: Int
        public var rounds: Int

        public init(work: Int = 25, rest: Int = 5, longRest: Int = 15, rounds: Int = 4) {
            (self.work, self.rest, self.longRest, self.rounds) = (work, rest, longRest, rounds)
        }
    }

    public let plan: Plan
    public private(set) var phase = Phase.work
    /// The round being worked on, or the one just finished during a break. Starts at 1.
    public private(set) var round = 1

    public init(plan: Plan = Plan()) { self.plan = plan }

    public var minutes: Int {
        switch phase {
        case .work: return plan.work
        case .rest: return plan.rest
        case .longRest: return plan.longRest
        }
    }

    public var title: String {
        switch phase {
        case .work: return "Focus \(round) of \(plan.rounds)"
        case .rest: return "Short break"
        case .longRest: return "Long break"
        }
    }

    /// False when that was the last of it.
    public mutating func advance() -> Bool {
        switch phase {
        case .work: phase = round >= plan.rounds ? .longRest : .rest
        case .rest:
            round += 1
            phase = .work
        case .longRest: return false
        }
        return true
    }
}
