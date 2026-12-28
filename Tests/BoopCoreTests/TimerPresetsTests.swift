import XCTest
@testable import BoopCore

final class TimerPresetsTests: XCTestCase {
    func testKeepsThemSortedAndFew() {
        var presets = TimerPresets([25, 5, 5, 0, 900])
        XCTAssertEqual(presets.minutes, [5, 25])
        XCTAssertTrue(presets.add(10))
        XCTAssertFalse(presets.add(10))
        XCTAssertEqual(presets.minutes, [5, 10, 25])
        XCTAssertTrue(presets.add(30) && presets.add(40))
        XCTAssertFalse(presets.add(50))
        presets.remove(5)
        XCTAssertEqual(presets.minutes, [10, 25, 30, 40])
    }

    func testStepsGrowWithTheLength() {
        XCTAssertEqual(TimerPresets.step(9, up: true), 10)
        XCTAssertEqual(TimerPresets.step(10, up: true), 15)
        XCTAssertEqual(TimerPresets.step(10, up: false), 9)
        XCTAssertEqual(TimerPresets.step(12, up: true), 15)
        XCTAssertEqual(TimerPresets.step(12, up: false), 10)
        XCTAssertEqual(TimerPresets.step(60, up: true), 75)
        XCTAssertEqual(TimerPresets.step(60, up: false), 55)
        XCTAssertEqual(TimerPresets.step(1, up: false), 1)
        XCTAssertEqual(TimerPresets.step(600, up: true), 600)
    }
}
