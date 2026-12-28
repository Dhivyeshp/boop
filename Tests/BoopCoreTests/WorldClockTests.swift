import XCTest
@testable import BoopCore

final class WorldClockTests: XCTestCase {
    let noon = Date(timeIntervalSince1970: 1_700_006_400) // 00:00 UTC, 15 November 2023

    func testCityNames() {
        XCTAssertEqual(WorldClock("America/Argentina/Buenos_Aires")?.city, "Buenos Aires")
        XCTAssertNil(WorldClock("GMT"))
        XCTAssertNil(WorldClock("Nowhere/Atlantis"))
    }

    func testDifferenceFromHome() {
        let london = TimeZone(identifier: "Europe/London")!
        XCTAssertEqual(WorldClock("Asia/Tokyo")?.difference(from: london, at: noon), "+9 h")
        XCTAssertEqual(WorldClock("Asia/Kolkata")?.difference(from: london, at: noon), "+5:30 h")
        XCTAssertEqual(WorldClock("America/New_York")?.difference(from: london, at: noon), "Yesterday, -5 h")
        XCTAssertEqual(WorldClock("Asia/Tokyo")?.difference(from: TimeZone(identifier: "America/New_York")!, at: noon), "Tomorrow, +14 h")
        XCTAssertEqual(WorldClock("Europe/London")?.difference(from: london, at: noon), "Same time")
    }

    func testSearchFindsCities() {
        XCTAssertEqual(WorldClock.search("tok").first?.city, "Tokyo")
        XCTAssertTrue(WorldClock.search("york").contains { $0.city == "New York" })
        XCTAssertTrue(WorldClock.search("  ").isEmpty)
    }

    func testCitiesWithoutAZoneOfTheirOwn() {
        let dallas = WorldClock.search("dallas").first
        XCTAssertEqual(dallas?.city, "Dallas")
        XCTAssertEqual(dallas?.zone.identifier, "America/Chicago")
        XCTAssertEqual(dallas.flatMap { WorldClock($0.id) }, dallas, "it comes back from the settings")
        XCTAssertNotEqual(dallas, WorldClock("America/Chicago"))
        XCTAssertEqual(WorldClock.search("medellín").first?.city, "Medellin")
        XCTAssertTrue(WorldClock.search("worth").contains { $0.city == "Fort Worth" })
    }

    func testEveryCityIsInARealZoneAndThereOnce() {
        XCTAssertGreaterThan(Cities.all.count, 200)
        for city in Cities.all { XCTAssertNotNil(WorldClock(city.zone + "#" + city.name), city.name) }
        XCTAssertEqual(Set(Cities.all.map(\.name)).count, Cities.all.count)
        XCTAssertEqual(WorldClock.search("montreal").count, 1)
        XCTAssertEqual(WorldClock.search("norfolk").count, 2, "the island and the one in Virginia")
    }
}
