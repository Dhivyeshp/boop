import Foundation

/// A value that is pulled to its target and keeps its speed when the target moves, so motion never jumps.
public struct Spring: Sendable {
    public var value: Double
    public var target: Double
    public var velocity = 0.0
    let stiffness: Double
    let damping: Double

    /// `bounce` 0 settles without overshooting, toward 1 it wobbles for long.
    public init(_ value: Double, stiffness: Double, bounce: Double) {
        self.value = value
        target = value
        self.stiffness = stiffness
        damping = 2 * stiffness.squareRoot() * (1 - bounce)
    }

    mutating func step(_ time: Double) {
        velocity += ((target - value) * stiffness - velocity * damping) * time
        value += velocity * time
    }

    mutating func settle() {
        value = target
        velocity = 0
    }
}
