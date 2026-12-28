import XCTest
@testable import BoopCore

final class FocusSessionTests: XCTestCase {
    func testBreaksBetweenRoundsAndALongOneAtTheEnd() {
        var session = FocusSession(plan: .init(work: 25, rest: 5, longRest: 15, rounds: 2))
        XCTAssertEqual(session.title, "Focus 1 of 2")
        XCTAssertTrue(session.advance())
        XCTAssertEqual(session.minutes, 5)
        XCTAssertTrue(session.advance())
        XCTAssertEqual(session.title, "Focus 2 of 2")
        XCTAssertTrue(session.advance())
        XCTAssertEqual(session.phase, .longRest)
        XCTAssertEqual(session.minutes, 15)
        XCTAssertFalse(session.advance())
    }
}
