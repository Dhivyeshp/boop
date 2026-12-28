import XCTest
@testable import BoopCore

final class QuietMomentTests: XCTestCase {
    func testWaitsUntilTheMacHasBeenStill() {
        XCTAssertFalse(QuietMoment(idle: 299).isQuiet(after: 300))
        XCTAssertTrue(QuietMoment(idle: 300).isQuiet(after: 300))
    }

    func testNothingThatWouldBeLostIsInterrupted() {
        XCTAssertFalse(QuietMoment(idle: 9_000, isNotchOpen: true).isQuiet(after: 300))
        XCTAssertFalse(QuietMoment(idle: 9_000, isTiming: true).isQuiet(after: 300))
        XCTAssertFalse(QuietMoment(idle: 9_000, isKeepingAwake: true).isQuiet(after: 300))
        XCTAssertFalse(QuietMoment(idle: 9_000, hasDraft: true).isQuiet(after: 300))
    }
}
