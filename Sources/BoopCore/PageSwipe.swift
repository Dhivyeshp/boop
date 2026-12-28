import Foundation

/// Turns scrolling into page changes: one per swipe, however far or fast it goes.
public struct PageSwipe: Sendable {
    public enum Phase: Sendable { case began, changed, ended }

    static let distance: CGFloat = 36
    static let wheelPause: TimeInterval = 0.25

    private var x: CGFloat = 0
    private var y: CGFloat = 0
    private var isDone = true
    private var lastWheel = Date.distantPast

    public init() {}

    /// Two fingers on a trackpad. If a list under the pointer can move, the whole swipe is left to it. Returns 1 for the next page, -1 for the previous, 0 for neither.
    public mutating func track(dx: CGFloat, dy: CGFloat, phase: Phase, listCanScroll: Bool = false) -> Int {
        if phase == .began { (x, y, isDone) = (0, 0, false) }
        if listCanScroll { isDone = true }
        guard !isDone else { return 0 }
        x += dx
        y += dy
        if phase == .ended { isDone = true }
        // Clearly sideways, so scrolling up and down doesn't turn the page.
        guard abs(x) >= Self.distance, abs(x) > abs(y) * 1.5 else { return 0 }
        isDone = true
        return x < 0 ? 1 : -1
    }

    /// A mouse wheel, which sends separate clicks instead of a gesture.
    public mutating func wheel(delta: CGFloat, now: Date) -> Int {
        guard delta != 0, now.timeIntervalSince(lastWheel) >= Self.wheelPause else { return 0 }
        lastWheel = now
        return delta < 0 ? 1 : -1
    }
}
