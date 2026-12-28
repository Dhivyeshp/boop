import XCTest
@testable import BoopCore

final class StopwatchTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_000)
    func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    func testCountsOnlyWhileRunning() {
        var watch = Stopwatch()
        XCTAssertTrue(watch.isFresh)
        watch.toggle(now: at(0))
        XCTAssertEqual(watch.elapsed(at: at(5)), 5)
        watch.toggle(now: at(5))
        XCTAssertEqual(watch.elapsed(at: at(60)), 5)
        watch.toggle(now: at(60))
        XCTAssertEqual(watch.elapsed(at: at(62)), 7)
    }

    func testLapsAreTheTimeSinceTheLastOne() {
        var watch = Stopwatch()
        watch.lap(now: at(0))
        XCTAssertTrue(watch.laps.isEmpty)
        watch.toggle(now: at(0))
        watch.lap(now: at(10))
        watch.lap(now: at(14))
        XCTAssertEqual(watch.laps, [10, 4])
        watch.reset()
        XCTAssertTrue(watch.isFresh && watch.laps.isEmpty)
    }

    func testLabelShowsTenths() {
        XCTAssertEqual(Stopwatch.label(65.38), "1:05.3")
        XCTAssertEqual(Stopwatch.label(0.3), "0:00.3")
        XCTAssertEqual(Stopwatch.label(-1), "0:00.0")
    }
}
