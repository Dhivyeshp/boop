import XCTest
@testable import BoopCore

final class UpcomingEventTests: XCTestCase {
    func testJoiningOpensShortlyBefore() {
        let start = Date(timeIntervalSince1970: 10_000)
        let event = UpcomingEvent(title: "a", start: start, end: start.addingTimeInterval(60), isAllDay: false, call: URL(string: "https://meet.google.com/abc"))
        XCTAssertFalse(event.isJoinable(at: start.addingTimeInterval(-700)))
        XCTAssertTrue(event.isJoinable(at: start.addingTimeInterval(-500)))
        XCTAssertFalse(event.isJoinable(at: start.addingTimeInterval(60)))
        XCTAssertFalse(UpcomingEvent(title: "a", start: start, end: start, isAllDay: false).isJoinable(at: start))
    }

    let now = Date(timeIntervalSince1970: 100_000)

    private func event(_ title: String, from: Double, to: Double, allDay: Bool = false) -> UpcomingEvent {
        UpcomingEvent(title: title, start: now.addingTimeInterval(from * 60),
                      end: now.addingTimeInterval(to * 60), isAllDay: allDay)
    }

    func testPicksTheNextOneToStart() {
        let events = [event("Later", from: 90, to: 120), event("Soon", from: 10, to: 40),
                      event("On", from: -10, to: 20), event("Over", from: -60, to: -30),
                      event("Holiday", from: 1, to: 1_440, allDay: true)]
        XCTAssertEqual(UpcomingEvent.next(in: events, now: now)?.title, "Soon")
    }

    func testFallsBackToTheOneThatIsOn() {
        XCTAssertEqual(UpcomingEvent.next(in: [event("On", from: -10, to: 20)], now: now)?.title, "On")
        XCTAssertNil(UpcomingEvent.next(in: [event("Over", from: -60, to: -30)], now: now))
    }

    func testCountdown() {
        XCTAssertEqual(event("A", from: 11.5, to: 40).countdown(at: now), "in 12 min")
        XCTAssertEqual(event("A", from: -1, to: 40).countdown(at: now), "Now")
        XCTAssertNil(event("A", from: 60, to: 90).countdown(at: now))
    }
}
