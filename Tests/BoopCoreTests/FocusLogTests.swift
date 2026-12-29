import XCTest
@testable import BoopCore

final class FocusLogTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }()

    private func at(_ day: Int, _ hour: Int = 12) -> Date { calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))! }

    func testEarnsThingsOnce() {
        var log = FocusLog(), earned: [Outfit.Extra] = []
        for _ in 0..<40 { earned += log.finishRound(at: at(2), in: calendar) }
        XCTAssertEqual(earned, [.flower, .beanie, .bowTie, .wizardHat, .topHat])
        XCTAssertEqual(log.toEarn, [.halo])
        XCTAssertEqual(log.missing(for: .halo), "focus 3 days in a row")
        XCTAssertNil(log.missing(for: .beanie))
    }

    func testWhatWasFreeStaysFree() {
        XCTAssertEqual(FocusLog().wardrobe, [.none, .bow, .partyHat, .crown, .glasses, .headphones])
        XCTAssertEqual(FocusLog().missing(for: .flower), "1 more round of focus")
    }

    func testDaysInARow() {
        var log = FocusLog()
        // Across the start of summer time, and late in the evening.
        for day in 7...8 { XCTAssertFalse(log.finishRound(at: at(day, 23), in: calendar).contains(.halo)) }
        XCTAssertEqual(log.finishRound(at: at(9, 1), in: calendar), [.halo])
        XCTAssertEqual(log.streak(at: at(9), in: calendar), 3)
        XCTAssertEqual(log.summary(at: at(9), in: calendar), "Level 2, 3 days in a row")
        XCTAssertEqual(log.streak(at: at(10, 23), in: calendar), 3)
        XCTAssertEqual(log.streak(at: at(11), in: calendar), 0)
        _ = log.finishRound(at: at(12), in: calendar)
        XCTAssertEqual(log.streak(at: at(12), in: calendar), 1)
        XCTAssertTrue(log.has(.halo))
    }

    func testLevels() {
        var log = FocusLog(), levels = [log.level]
        for _ in 0..<100 { _ = log.finishRound(at: at(2), in: calendar); levels.append(log.level) }
        XCTAssertEqual([0, 1, 3, 4, 10, 20, 35, 50, 74, 75, 100].map { levels[$0] }, [1, 2, 2, 3, 4, 5, 6, 7, 7, 8, 9])
    }

    func testSurvivesBeingStored() throws {
        var log = FocusLog()
        _ = log.finishRound(at: at(2), in: calendar)
        XCTAssertEqual(try JSONDecoder().decode(FocusLog.self, from: JSONEncoder().encode(log)), log)
    }
}
