import Foundation

/// The timers that are going, the one that ends first at the front.
public struct TimerShelf: Equatable, Sendable {
    public struct Item: Identifiable, Equatable, Sendable {
        public let id: UUID
        public var countdown: Countdown
    }

    public static let limit = 4
    public private(set) var items: [Item] = []

    public init() {}

    public var isFull: Bool { items.count >= Self.limit }

    /// The one to show beside the camera: the next to ring, or a paused one if all are paused.
    public func leading(at now: Date) -> Item? { items.first { !$0.countdown.isPaused } ?? items.first }

    @discardableResult
    public mutating func add(_ countdown: Countdown, now: Date) -> UUID? {
        guard !isFull else { return nil }
        let item = Item(id: UUID(), countdown: countdown)
        items.append(item)
        sort(now)
        return item.id
    }

    public mutating func change(_ id: UUID, now: Date, _ body: (inout Countdown) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        body(&items[index].countdown)
        sort(now)
    }

    public mutating func remove(_ id: UUID) { items.removeAll { $0.id == id } }

    /// Takes out what has finished and returns how many that were.
    public mutating func removeFinished(at now: Date) -> Int {
        let before = items.count
        items.removeAll { !$0.countdown.isPaused && $0.countdown.remaining(at: now) <= 0 }
        return before - items.count
    }

    /// Seconds until the next one rings; nil if none is running.
    public func nextRing(at now: Date) -> TimeInterval? {
        items.filter { !$0.countdown.isPaused }.map { $0.countdown.remaining(at: now) }.min()
    }

    private mutating func sort(_ now: Date) {
        items.sort { $0.countdown.remaining(at: now) < $1.countdown.remaining(at: now) }
    }
}
