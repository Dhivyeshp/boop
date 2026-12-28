import XCTest
@testable import BoopCore

final class PowerBudgetTests: XCTestCase {
    func testLeastPowerWins() {
        XCTAssertEqual(PowerBudget(isPluggedIn: true, isLowPower: false, isScreenOn: true), .pluggedIn)
        XCTAssertEqual(PowerBudget(isPluggedIn: false, isLowPower: false, isScreenOn: true), .battery)
        XCTAssertEqual(PowerBudget(isPluggedIn: true, isLowPower: true, isScreenOn: true), .saver)
        XCTAssertEqual(PowerBudget(isPluggedIn: true, isLowPower: false, isScreenOn: false), .screenOff)
    }

    func testCharacterComesToRest() {
        var motion = CharacterMotion()
        XCTAssertTrue(motion.isResting)
        motion.take(.init(mood: .booped, boops: 1))
        XCTAssertFalse(motion.isResting)
        motion.take(.init(boops: 1))
        for _ in 0..<240 { motion.advance(by: 1.0 / 60) }
        XCTAssertTrue(motion.isResting, "it must stop asking for a fast screen within four seconds")
    }
}
