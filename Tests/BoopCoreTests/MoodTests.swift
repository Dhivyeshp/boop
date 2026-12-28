import XCTest
@testable import BoopCore

final class MoodTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_000)

    func testFallsAsleepAndWakesUp() {
        var feelings = Feelings(now: now)
        XCTAssertEqual(feelings.mood(at: now), .awake)
        let later = now.addingTimeInterval(Feelings.sleepsAfter)
        XCTAssertEqual(feelings.mood(at: later), .asleep)
        feelings.stir(now: later)
        XCTAssertEqual(feelings.mood(at: later), .awake)
    }

    func testBatteryMoods() {
        var feelings = Feelings(now: now)
        feelings.batteryPercent = 15
        XCTAssertEqual(feelings.mood(at: now), .tired)
        feelings.isCharging = true
        XCTAssertEqual(feelings.mood(at: now), .happy)
    }

    func testMusicKeepsBoopUp() {
        var feelings = Feelings(now: now)
        feelings.isMusicPlaying = true
        XCTAssertEqual(feelings.mood(at: now.addingTimeInterval(9_999)), .grooving)
    }

    func testShortReactionsWinAndPass() {
        var feelings = Feelings(now: now)
        feelings.isMusicPlaying = true
        feelings.finishTimer(now: now)
        XCTAssertEqual(feelings.mood(at: now), .proud)
        feelings.boop(now: now)
        XCTAssertEqual(feelings.mood(at: now), .booped)
        XCTAssertEqual(feelings.mood(at: now.addingTimeInterval(1)), .proud)
        XCTAssertEqual(feelings.mood(at: now.addingTimeInterval(7)), .grooving)
    }

    func testManyQuickBoopsTickle() {
        var slow = Feelings(now: now), quick = Feelings(now: now)
        for n in 0..<Feelings.ticklesAt {
            slow.boop(now: now.addingTimeInterval(Double(n) * 2))
            quick.boop(now: now.addingTimeInterval(Double(n) * 0.3))
        }
        XCTAssertEqual(slow.mood(at: now.addingTimeInterval(10)), .booped)
        XCTAssertEqual(quick.mood(at: now.addingTimeInterval(2)), .tickled)
        XCTAssertEqual(quick.mood(at: now.addingTimeInterval(5)), .awake)
    }

    func testAFileNearbyIsExciting() {
        var feelings = Feelings(now: now)
        feelings.isOffered = true
        XCTAssertEqual(feelings.mood(at: now.addingTimeInterval(9_999)), .excited)
    }

    func testGazeFollowsWhatIsNear() {
        let eyes = CGPoint(x: 100, y: 100)
        XCTAssertEqual(Gaze.toward(CGPoint(x: 400, y: 100), from: eyes), CGPoint(x: 1, y: 0))
        XCTAssertEqual(Gaze.toward(CGPoint(x: 100, y: -200), from: eyes), CGPoint(x: 0, y: -1))
        XCTAssertEqual(Gaze.toward(eyes, from: eyes), .zero)
        XCTAssertEqual(Gaze.toward(CGPoint(x: 2_000, y: 100), from: eyes), .zero)
        XCTAssertEqual(Gaze.toward(CGPoint(x: 105, y: 100), from: eyes), .zero)
    }

    func testFaceShowsOnlyWhenNothingElseDoes() {
        var arbiter = ActivityArbiter()
        arbiter.hasFace = true
        XCTAssertEqual(arbiter.current(at: now), .face)
        arbiter.isMusicPlaying = true
        XCTAssertEqual(arbiter.current(at: now), .music)
    }

    func testFidgetsCoverEverythingAndBlinkMost() {
        let picks = stride(from: 0.0, to: 1.0, by: 0.01).map(Fidget.pick)
        XCTAssertEqual(Set(picks), Set(Fidget.allCases))
        let count = Dictionary(grouping: picks) { $0 }.mapValues(\.count)
        XCTAssertEqual(count.max { $0.value < $1.value }?.key, .blink)
        XCTAssertGreaterThanOrEqual(count[.blink]! + count[.blinkTwice]! + count[.wink]!, 50)
    }

    func testFidgetsLessOftenOnBattery() {
        XCTAssertLessThan(PowerBudget.pluggedIn.fidgetPause.upperBound, PowerBudget.battery.fidgetPause.upperBound)
    }
}
