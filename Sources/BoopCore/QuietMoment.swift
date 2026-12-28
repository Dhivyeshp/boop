import Foundation

/// Whether Boop can close and open again without anyone losing something.
public struct QuietMoment: Equatable, Sendable {
    /// How long the keyboard and pointer have been still.
    public var idle: TimeInterval
    public var isNotchOpen: Bool
    /// A timer, a focus session or the stopwatch: none of them outlives a restart.
    public var isTiming: Bool
    public var isKeepingAwake: Bool
    /// Something typed to Claude but not sent.
    public var hasDraft: Bool

    public init(idle: TimeInterval, isNotchOpen: Bool = false, isTiming: Bool = false, isKeepingAwake: Bool = false, hasDraft: Bool = false) {
        (self.idle, self.isNotchOpen, self.isTiming, self.isKeepingAwake, self.hasDraft) = (idle, isNotchOpen, isTiming, isKeepingAwake, hasDraft)
    }

    public func isQuiet(after stillness: TimeInterval) -> Bool {
        idle >= stillness && !isNotchOpen && !isTiming && !isKeepingAwake && !hasDraft
    }
}
