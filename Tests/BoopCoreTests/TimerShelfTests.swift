import XCTest
@testable import BoopCore

final class TimerShelfTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_000)

    func testTheNextToRingLeads() {
        var shelf = TimerShelf()
        let long = shelf.add(Countdown(duration: 600, now: start), now: start)
        let short = shelf.add(Countdown(duration: 60, now: start), now: start)
        XCTAssertEqual(shelf.leading(at: start)?.id, short)
        XCTAssertEqual(shelf.nextRing(at: start), 60)
        shelf.change(short!, now: start) { $0.toggle(now: start) }
        XCTAssertEqual(shelf.leading(at: start)?.id, long)
        XCTAssertEqual(shelf.nextRing(at: start), 600)
    }

    func testOnlyFinishedOnesLeave() {
        var shelf = TimerShelf()
        shelf.add(Countdown(duration: 60, now: start), now: start)
        shelf.add(Countdown(duration: 600, now: start), now: start)
        XCTAssertEqual(shelf.removeFinished(at: start.addingTimeInterval(61)), 1)
        XCTAssertEqual(shelf.items.count, 1)
    }

    func testThereIsAnEndToHowMany() {
        var shelf = TimerShelf()
        for _ in 0..<TimerShelf.limit { XCTAssertNotNil(shelf.add(Countdown(duration: 60, now: start), now: start)) }
        XCTAssertNil(shelf.add(Countdown(duration: 60, now: start), now: start))
    }
}
