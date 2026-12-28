import XCTest
@testable import BoopCore

final class CoatTests: XCTestCase {
    let fur = SIMD3(1, 0.76, 0.83)

    func testPinkIsUntouched() { XCTAssertEqual(Coat.pink.tone(fur), fur) }

    func testOtherCoatsLeanTheRightWay() {
        let sky = Coat.sky.tone(fur), mint = Coat.mint.tone(fur), honey = Coat.honey.tone(fur)
        XCTAssertEqual(sky.max(), sky.z)
        XCTAssertEqual(mint.max(), mint.y)
        XCTAssertEqual(honey.min(), honey.z)
        XCTAssertLessThan(Coat.cocoa.tone(fur).max(), 0.8)
    }

    func testStaysInRange() {
        for coat in Coat.allCases {
            for color in [fur, SIMD3(1, 0.5, 0.57), SIMD3(0.8, 0.42, 0.53), SIMD3(0, 0, 0), SIMD3(1, 1, 1)] {
                let toned = coat.tone(color)
                XCTAssertTrue(toned.min() >= 0 && toned.max() <= 1, "\(coat) \(toned)")
            }
        }
    }
}
