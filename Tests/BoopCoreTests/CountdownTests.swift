import XCTest
@testable import BoopCore

final class CountdownTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_000)

    func testCountsDownAndStopsAtZero() {
        let timer = Countdown(duration: 60, now: start)
        XCTAssertEqual(timer.label(at: start), "1:00")
        XCTAssertEqual(timer.label(at: start.addingTimeInterval(0.5)), "1:00")
        XCTAssertEqual(timer.label(at: start.addingTimeInterval(1)), "0:59")
        XCTAssertEqual(timer.fraction(at: start.addingTimeInterval(30)), 0.5)
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(90)), 0)
        XCTAssertEqual(timer.label(at: start.addingTimeInterval(90)), "0:00")
    }

    func testPauseHoldsTheTimeLeft() {
        var timer = Countdown(duration: 60, now: start)
        timer.toggle(now: start.addingTimeInterval(20))
        XCTAssertTrue(timer.isPaused)
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(500)), 40)
        timer.toggle(now: start.addingTimeInterval(500))
        XCTAssertFalse(timer.isPaused)
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(510)), 30)
    }

    func testAddingTimeWorksRunningAndPaused() {
        var timer = Countdown(duration: 60, now: start)
        timer.add(60)
        XCTAssertEqual(timer.remaining(at: start), 120)
        timer.toggle(now: start)
        timer.add(60)
        XCTAssertEqual(timer.remaining(at: start), 180)
    }

    func testTimerShowsOverMusicButUnderAlerts() {
        var arbiter = ActivityArbiter()
        arbiter.isMusicPlaying = true
        arbiter.hasTimer = true
        XCTAssertEqual(arbiter.current(at: start), .timer)
        arbiter.show(.volume(level: 0.5, muted: false), for: 1, now: start)
        XCTAssertEqual(arbiter.current(at: start), .volume(level: 0.5, muted: false))
    }
}
