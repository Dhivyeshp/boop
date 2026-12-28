import XCTest
@testable import BoopCore

final class BreakRemindersTests: XCTestCase {
    func testEachComesAfterItsOwnTime() {
        var reminders = BreakReminders()
        var seen: [Int: BreakReminders.Kind] = [:]
        for minute in 1...50 { seen[minute] = reminders.tick(60, idle: 0, on: [.eyes, .stand]) }
        XCTAssertEqual(seen, [20: .eyes, 40: .eyes, 50: .stand])
    }

    func testBeingAwayStartsOver() {
        var reminders = BreakReminders()
        for _ in 1...19 { XCTAssertNil(reminders.tick(60, idle: 0, on: [.eyes])) }
        XCTAssertNil(reminders.tick(60, idle: 400, on: [.eyes]))
        for _ in 1...19 { XCTAssertNil(reminders.tick(60, idle: 0, on: [.eyes])) }
        XCTAssertEqual(reminders.tick(60, idle: 0, on: [.eyes]), .eyes)
    }

    func testOnesTurnedOffStaySilent() {
        var reminders = BreakReminders()
        for _ in 1...200 { XCTAssertNil(reminders.tick(60, idle: 0, on: [])) }
    }
}
