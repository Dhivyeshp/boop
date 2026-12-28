import XCTest
@testable import BoopCore

final class TintTests: XCTestCase {
    func testDarkColorsBecomeReadableAndKeepTheirHue() {
        let tint = Tint(red: 0.3, green: 0.2, blue: 0.1).vivid
        XCTAssertEqual(tint.red, 0.85, accuracy: 0.001)
        XCTAssertGreaterThan(tint.red, tint.green)
        XCTAssertGreaterThan(tint.green, tint.blue)
        XCTAssertGreaterThanOrEqual(tint.blue, 0)
    }

    func testGrayAndBlackStayNeutral() {
        let gray = Tint(red: 0.4, green: 0.41, blue: 0.4).vivid
        XCTAssertEqual(gray.red, gray.blue)
        XCTAssertEqual(Tint(red: 0, green: 0, blue: 0).vivid.red, 0.8)
    }
}
