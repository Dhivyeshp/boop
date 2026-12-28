import XCTest
@testable import BoopCore

final class PageSwipeTests: XCTestCase {
    func testOneSwipeTurnsOnePage() {
        var swipe = PageSwipe()
        XCTAssertEqual(swipe.track(dx: -20, dy: 0, phase: .began), 0)
        XCTAssertEqual(swipe.track(dx: -20, dy: 2, phase: .changed), 1)
        XCTAssertEqual(swipe.track(dx: -200, dy: 0, phase: .changed), 0)
        XCTAssertEqual(swipe.track(dx: 50, dy: 0, phase: .began), -1)
    }

    func testVerticalAndShortSwipesDoNothing() {
        var swipe = PageSwipe()
        XCTAssertEqual(swipe.track(dx: -40, dy: 60, phase: .began), 0)
        XCTAssertEqual(swipe.track(dx: -10, dy: 0, phase: .began), 0)
        XCTAssertEqual(swipe.track(dx: 0, dy: 0, phase: .ended), 0)
        XCTAssertEqual(swipe.track(dx: -90, dy: 0, phase: .changed), 0)
    }

    func testListGetsTheWholeSwipeEvenAfterItReachesItsEnd() {
        var swipe = PageSwipe()
        XCTAssertEqual(swipe.track(dx: -5, dy: 0, phase: .began, listCanScroll: true), 0)
        XCTAssertEqual(swipe.track(dx: -90, dy: 0, phase: .changed), 0)
        XCTAssertEqual(swipe.track(dx: -90, dy: 0, phase: .began), 1)
    }

    func testWheelClicksAreSpacedOut() {
        var swipe = PageSwipe()
        let now = Date(timeIntervalSince1970: 1_000)
        XCTAssertEqual(swipe.wheel(delta: -1, now: now), 1)
        XCTAssertEqual(swipe.wheel(delta: -1, now: now.addingTimeInterval(0.1)), 0)
        XCTAssertEqual(swipe.wheel(delta: 1, now: now.addingTimeInterval(0.3)), -1)
    }
}
