import Foundation

/// The timer lengths to start with one click, shortest first.
public struct TimerPresets: Equatable, Sendable {
    public static let limit = 5
    public static let range = 1...600
    public static let usual = TimerPresets([5, 15, 25, 45])

    public private(set) var minutes: [Int]

    public init(_ minutes: [Int]) {
        self.minutes = Array(Set(minutes.filter(Self.range.contains))).sorted().prefix(Self.limit).map { $0 }
    }

    public func contains(_ minute: Int) -> Bool { minutes.contains(minute) }

    /// False if there is no room, or it is there already.
    public mutating func add(_ minute: Int) -> Bool {
        guard minutes.count < Self.limit, Self.range.contains(minute), !contains(minute) else { return false }
        minutes = (minutes + [minute]).sorted()
        return true
    }

    public mutating func remove(_ minute: Int) { minutes.removeAll { $0 == minute } }

    /// The next length up or down: single minutes at first, then fives, then quarters of an hour.
    public static func step(_ minute: Int, up: Bool) -> Int {
        let from = up ? minute : minute - 1
        let size = from < 10 ? 1 : from < 60 ? 5 : 15
        let next = up ? (minute / size + 1) * size : (minute - 1) / size * size
        return min(max(next, range.lowerBound), range.upperBound)
    }
}
