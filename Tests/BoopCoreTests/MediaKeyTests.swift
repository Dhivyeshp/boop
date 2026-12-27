import XCTest
@testable import BoopCore

final class MediaKeyTests: XCTestCase {
    func testDecodesKeyAndDirection() throws {
        let down = try XCTUnwrap(MediaKey.decode(1 << 16 | 0xA << 8))
        XCTAssertEqual(down.key, .volumeDown)
        XCTAssertTrue(down.isDown)
        let up = try XCTUnwrap(MediaKey.decode(7 << 16 | 0xB << 8))
        XCTAssertEqual(up.key, .mute)
        XCTAssertFalse(up.isDown)
    }

    func testLeavesPlayAndPauseAlone() {
        XCTAssertNil(MediaKey.decode(16 << 16 | 0xA << 8))
    }

    func testStepsSnapToTheScaleAndStopAtTheEnds() {
        XCTAssertEqual(LevelStep.next(from: 0.5, up: true, fine: false), 0.5625)
        XCTAssertEqual(LevelStep.next(from: 0.4999, up: false, fine: false), 0.4375)
        XCTAssertEqual(LevelStep.next(from: 0.5, up: true, fine: true), 0.515625)
        XCTAssertEqual(LevelStep.next(from: 1, up: true, fine: false), 1)
        XCTAssertEqual(LevelStep.next(from: 0, up: false, fine: false), 0)
    }
}
