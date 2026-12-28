import XCTest
@testable import BoopCore

final class PageOrderTests: XCTestCase {
    func testKeepsTheStoredOrderAndAddsNewPages() {
        let order = PageOrder(known: ["a", "b", "c"], stored: ["c", "gone", "a", "c"])
        XCTAssertEqual(order.all, ["c", "a", "b"])
    }

    func testMovingAndHiding() {
        var order = PageOrder(known: ["a", "b", "c"])
        order.move("a", by: 1)
        order.move("c", by: 1)
        XCTAssertEqual(order.all, ["b", "a", "c"])
        order.toggle("b")
        XCTAssertEqual(order.visible, ["a", "c"])
        XCTAssertEqual(order.neighbor(of: "a", by: 1), "c")
        XCTAssertNil(order.neighbor(of: "a", by: -1))
        XCTAssertEqual(order.neighbor(of: "b", by: 1), "a")
    }

    func testOnePageAlwaysStays() {
        var order = PageOrder(known: ["a", "b"], hidden: ["a"])
        order.toggle("b")
        XCTAssertEqual(order.visible, ["b"])
        XCTAssertEqual(PageOrder(known: ["a"], hidden: ["a"]).visible, ["a"])
    }
}
