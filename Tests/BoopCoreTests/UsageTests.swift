import XCTest
@testable import BoopCore

final class UsageTests: XCTestCase {
    func testLoadBetweenTwoReadings() {
        let before = ProcessorTicks(busy: 100, idle: 900)
        XCTAssertEqual(ProcessorTicks(busy: 125, idle: 975).load(since: before), 0.25)
        XCTAssertNil(before.load(since: before))
        XCTAssertNil(ProcessorTicks(busy: 1, idle: 1).load(since: before))
    }

    func testRates() {
        XCTAssertEqual(Transfer.rate(from: 0, to: 24_000, over: 2), "12 KB/s")
        XCTAssertEqual(Transfer.rate(from: 0, to: 2_500_000, over: 1), "2.5 MB/s")
        XCTAssertEqual(Transfer.rate(from: 10, to: 5, over: 1), "0 KB/s")
    }
}
