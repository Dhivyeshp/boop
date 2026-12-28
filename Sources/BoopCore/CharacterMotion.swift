#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// What the 3D Boop is up to.
public struct CharacterPose: Equatable, Sendable {
    public var mood = Mood.awake
    public var gaze = CGPoint.zero
    public var isBlinking = false
    public var isHopping = false
    public var isTilted = false
    /// Held down by a finger.
    public var isPressed = false
    /// Goes up with every boop.
    public var boops = 0

    public init(mood: Mood = .awake, gaze: CGPoint = .zero, isBlinking: Bool = false, isHopping: Bool = false,
                isTilted: Bool = false, isPressed: Bool = false, boops: Int = 0) {
        (self.mood, self.gaze, self.isBlinking, self.isHopping) = (mood, gaze, isBlinking, isHopping)
        (self.isTilted, self.isPressed, self.boops) = (isTilted, isPressed, boops)
    }
}

/// Moves the 3D Boop frame by frame. Everything is a spring or a steady rhythm that fades in and out,
/// so a boop in the middle of anything carries on from where Boop is.
public struct CharacterMotion: Sendable {
    public enum Eyes: Sendable { case open, happy, sleepy }

    public private(set) var eyes = Eyes.open
    /// From 0, closed, to 1.
    public private(set) var openness = 1.0
    public private(set) var isMouthOpen = false
    /// Shrinks to nothing while the mouth changes shape.
    public private(set) var mouthSize = 1.0
    public private(set) var squash = Spring(1, stiffness: 300, bounce: 0.62)
    public private(set) var lift = Spring(0, stiffness: 240, bounce: 0.35)
    public private(set) var lean = Spring(0, stiffness: 130, bounce: 0.4)
    public private(set) var antenna = Spring(0, stiffness: 150, bounce: 0.78)
    public private(set) var gazeX = Spring(0, stiffness: 160, bounce: 0.1)
    public private(set) var gazeY = Spring(0, stiffness: 160, bounce: 0.1)
    public private(set) var smileWidth = Spring(1, stiffness: 260, bounce: 0.2)
    public private(set) var smileHeight = Spring(1, stiffness: 260, bounce: 0.2)
    public private(set) var yawn = Spring(0, stiffness: 120, bounce: 0)

    private var lidSpeed = 0.0
    private var pose = CharacterPose()
    private var breath = 0.0, beat = 0.0, typing = 0.0
    private var danceAmount = 0.0, typingAmount = 0.0

    public init() {}

    // MARK: What to draw

    public var swell: Double { 0.012 * sin(breath * 2 * .pi) }
    public var sway: Double { danceAmount * 0.09 * sin(beat * 2 * .pi) }
    public var height: Double { max(lift.value, 0) + danceAmount * 0.035 * (1 - cos(beat * 4 * .pi)) }

    /// How far a paw is off the keys: bursts of typing, then a pause to think.
    public func tap(paw: Int) -> Double {
        let time = typing - Double(paw) * 0.09
        guard time > 0, time < 1.26 else { return 0 }
        return typingAmount * 0.07 * pow(sin(time / 0.18 * .pi), 2)
    }

    /// Only breathing, typing or dancing is left, which needs fewer frames.
    public var isResting: Bool {
        eyes == wantedEyes && abs(openness - wantedOpenness) < 0.01 && abs(lidSpeed) < 0.05 && isMouthOpen == wantsMouthOpen && mouthSize > 0.99
            && Self.springs.allSatisfy { abs(self[keyPath: $0].velocity) < 0.03 && abs(self[keyPath: $0].target - self[keyPath: $0].value) < 0.004 }
    }

    // MARK: Moving

    public mutating func take(_ next: CharacterPose) {
        let boops = next.boops - pose.boops
        pose = next
        if boops > 0 {
            // Let go of after a press it springs up; booped out of the blue it dips first.
            squash.velocity += squash.value < 0.97 ? 4.5 : -6
            lift.velocity += 1.6
            antenna.velocity += next.boops % 2 == 0 ? 9 : -9
        }
        let isSleepy = next.mood == .asleep || next.mood == .yawning, looks = !isSleepy && next.mood != .booped && next.mood != .tickled
        squash.target = next.isPressed ? 0.8 : next.isHopping ? 1.07 : 1
        lift.target = next.isHopping ? 0.2 : 0
        lean.target = next.isTilted ? -0.14 : next.mood == .asleep ? 0.08 : 0
        antenna.target = next.mood == .tired || isSleepy ? -0.9 : next.isTilted ? 0.35 : 0
        gazeX.target = looks ? next.gaze.x : 0
        gazeY.target = looks ? next.gaze.y : isSleepy ? -0.85 : 0
        smileWidth.target = next.mood == .proud ? 1.45 : 1
        smileHeight.target = next.mood == .tired ? -1 : next.mood == .proud ? 1.4 : 1
        yawn.target = next.mood == .yawning ? 1 : 0
    }

    public mutating func advance(by seconds: Double) {
        // After a pause, such as a closed notch, carry on rather than catch up.
        let time = seconds > 0 && seconds < 0.1 ? seconds : 1.0 / 60
        let steps = Int((time * 240).rounded(.up)), step = time / Double(steps)
        for _ in 0..<steps { move(step) }
        squash.value = min(max(squash.value, 0.62), 1.3)
    }

    /// Goes straight to the pose, for pictures and for people who prefer no motion.
    public mutating func settle(openness lids: Double? = nil) {
        for spring in Self.springs { self[keyPath: spring].settle() }
        (eyes, openness, isMouthOpen, mouthSize) = (wantedEyes, lids ?? wantedOpenness, wantsMouthOpen, 1)
        lidSpeed = 0
        (breath, danceAmount, typingAmount) = (0, 0, 0)
    }

    private static let springs: [WritableKeyPath<CharacterMotion, Spring>] =
        [\.squash, \.lift, \.lean, \.antenna, \.gazeX, \.gazeY, \.smileWidth, \.smileHeight, \.yawn]

    private var wantedEyes: Eyes {
        switch pose.mood {
        case .happy, .proud, .grooving, .booped, .tickled: return .happy
        case .asleep, .yawning: return .sleepy
        default: return .open
        }
    }
    /// A blink leaves a sliver of eye, which reads as lashes. Shut lids are bare.
    private var wantedOpenness: Double { eyes != .open ? 1 : pose.isBlinking ? 0.3 : pose.mood == .tired ? 0.5 : 1 }
    private var wantsMouthOpen: Bool { [.yawning, .booped, .grooving, .tickled, .excited].contains(pose.mood) }

    private mutating func move(_ time: Double) {
        for spring in Self.springs { self[keyPath: spring].step(time) }

        // Eyes and mouth change shape while they are nearly shut, like in a blink.
        if eyes != wantedEyes, openness < 0.12 { eyes = wantedEyes }
        // Lids start and stop softly, and open slower than they shut, as real ones do.
        let wanted = eyes != wantedEyes ? 0 : wantedOpenness, pace = wanted < openness ? 45.0 : 21
        lidSpeed += ((wanted - openness) * pace * pace - lidSpeed * 2 * pace) * time
        openness += lidSpeed * time
        if openness < 0 || openness > 1 { (openness, lidSpeed) = (min(max(openness, 0), 1), 0) }
        if isMouthOpen != wantsMouthOpen, mouthSize < 0.12 { isMouthOpen = wantsMouthOpen }
        mouthSize += ((isMouthOpen != wantsMouthOpen ? 0 : 1) - mouthSize) * (1 - exp(-38 * time))

        breath = (breath + time / (pose.mood == .asleep ? 4.4 : 3)).truncatingRemainder(dividingBy: 1)
        beat = (beat + time / 2.2).truncatingRemainder(dividingBy: 1)
        typing = (typing + time).truncatingRemainder(dividingBy: 3.2)
        let fade = 1 - exp(-5 * time)
        danceAmount += (([.grooving, .tickled].contains(pose.mood) ? 1 : 0) - danceAmount) * fade
        typingAmount += ((pose.mood == .awake || pose.mood == .tired ? 1 : 0) - typingAmount) * fade
    }
}
