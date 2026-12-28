import XCTest
@testable import BoopCore

final class HexColorTests: XCTestCase {
    func testWritesHex() {
        XCTAssertEqual(HexColor.text(red: 1, green: 0.533, blue: 0), "#FF8800")
        XCTAssertEqual(HexColor.text(red: -1, green: 2, blue: 0.5), "#00FF80")
    }
}
