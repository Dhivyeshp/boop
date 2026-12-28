import XCTest
@testable import BoopCore

final class CharacterMotionTests: XCTestCase {
    /// Everything that is drawn, in units where 1 is about the size of Boop.
    private func drawn(_ motion: CharacterMotion) -> [Double] {
        let eyes = [CharacterMotion.Eyes.open, .happy, .sleepy].map { $0 == motion.eyes ? motion.openness * 0.26 : 0 }
        let mouths = [true, false].map { $0 == motion.isMouthOpen ? motion.mouthSize * 0.1 : 0 }
        return [motion.squash.value, motion.height, motion.lean.value, motion.sway, motion.swell,
                motion.gazeX.value * 0.3, motion.gazeY.value * 0.07, motion.tap(paw: 0), motion.tap(paw: 1)] + eyes + mouths
    }

    func testNothingJumpsWhateverHappens() {
        var motion = CharacterMotion(), pose = CharacterPose(), random = SystemRandomNumberGenerator()
        var before = drawn(motion)
        for frame in 0..<6000 { // 100 seconds
            if frame % 7 == 0 {
                switch Int.random(in: 0..<7, using: &random) {
                case 0: pose.mood = Mood.allCases.randomElement()!
                case 1: pose.isPressed.toggle()
                case 2: (pose.isPressed, pose.boops, pose.mood) = (false, pose.boops + 1, .booped)
                case 3: pose.gaze = CGPoint(x: .random(in: -1...1), y: .random(in: -1...1))
                case 4: pose.isHopping.toggle()
                case 5: pose.isBlinking.toggle()
                default: pose.isTilted.toggle()
                }
                motion.take(pose)
            }
            XCTAssertEqual(drawn(motion), before, "taking a pose must not move anything by itself")
            motion.advance(by: 1.0 / 60)
            let now = drawn(motion)
            for (index, (a, b)) in zip(before, now).enumerated() { XCTAssertLessThan(abs(a - b), 0.2, "value \(index), frame \(frame)") }
            before = now
        }
    }

    func testABlinkGlides() {
        var motion = CharacterMotion(), seen = [motion.openness]
        for frame in 0..<45 {
            if frame == 0 { motion.take(.init(isBlinking: true)) }
            if frame == 9 { motion.take(.init()) } // after 0.15 s
            motion.advance(by: 1.0 / 60)
            seen.append(motion.openness)
        }
        XCTAssertLessThan(seen.min()!, 0.32, "it shuts, but for the lashes")
        XCTAssertGreaterThan(seen.last!, 0.98)
        XCTAssertLessThan(zip(seen, seen.dropFirst()).map { abs($0 - $1) }.max()!, 0.3)
        XCTAssertGreaterThan(seen.filter { $0 > 0.35 && $0 < 0.95 }.count, 8, "with frames in between")
    }

    func testPressSquashesAndLettingGoSpringsBack() {
        var motion = CharacterMotion()
        motion.take(.init(isPressed: true))
        for _ in 0..<5 { motion.advance(by: 1.0 / 60) }
        XCTAssertLessThan(motion.squash.value, 0.9)
        motion.take(.init(mood: .booped, boops: 1))
        var highest = 0.0
        for _ in 0..<120 {
            motion.advance(by: 1.0 / 60)
            highest = max(highest, motion.squash.value)
        }
        XCTAssertGreaterThan(highest, 1.05)
        XCTAssertEqual(motion.squash.value, 1, accuracy: 0.01)
    }

    func testEveryBoopCounts() {
        var motion = CharacterMotion()
        motion.take(.init(mood: .booped, boops: 1))
        for _ in 0..<60 { motion.advance(by: 1.0 / 60) }
        let rest = motion.squash.value
        motion.take(.init(mood: .booped, boops: 2))
        for _ in 0..<4 { motion.advance(by: 1.0 / 60) }
        XCTAssertLessThan(motion.squash.value, rest - 0.08)
    }

    func testLooksTheSameAtAnyFrameRate() {
        var values: [Double] = []
        for rate in [30.0, 60, 120] {
            var motion = CharacterMotion()
            motion.take(.init(mood: .booped, boops: 1))
            for _ in 0..<Int(rate / 5) { motion.advance(by: 1 / rate) }
            values.append(motion.squash.value)
        }
        XCTAssertEqual(values[0], values[2], accuracy: 0.005)
        XCTAssertEqual(values[1], values[2], accuracy: 0.005)
    }

    func testSettles() {
        var motion = CharacterMotion()
        motion.take(.init(mood: .asleep))
        motion.settle()
        XCTAssertEqual(motion.eyes, .sleepy)
        XCTAssertEqual(motion.antenna.value, -0.9)
    }
}
