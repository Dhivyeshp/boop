import XCTest
@testable import BoopCore

final class OutsideNoticeTests: XCTestCase {
    func notice(_ text: String) -> OutsideNotice? { URL(string: text).flatMap(OutsideNotice.init) }

    func testReadsTheLink() {
        let notice = notice("boop://show?text=Build+done%0Anow&symbol=hammer.fill&seconds=8")
        XCTAssertEqual(notice?.text, "Build done now")
        XCTAssertEqual(notice?.symbol, "hammer.fill")
        XCTAssertEqual(notice?.seconds, 8)
    }

    func testKeepsItShort() {
        XCTAssertEqual(notice("boop://show?text=\(String(repeating: "a", count: 500))&seconds=9999")?.text.count, 60)
        XCTAssertEqual(notice("boop://show?text=a&seconds=9999")?.seconds, 30)
        XCTAssertEqual(notice("boop://show?text=a")?.symbol, "bell.fill")
        XCTAssertNil(notice("boop://show?text=%20"))
        XCTAssertNil(notice("boop://quit?text=a"))
    }
}
