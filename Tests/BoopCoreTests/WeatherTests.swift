import XCTest
@testable import BoopCore

final class WeatherTests: XCTestCase {
    func testReadsTheForecast() {
        let data = Data(#"{"current":{"temperature_2m":18.6,"weather_code":61,"is_day":1},"daily":{"temperature_2m_max":[21.2],"temperature_2m_min":[-0.4]}}"#.utf8)
        let weather = Weather(data)
        XCTAssertEqual(weather?.words, "Rain")
        XCTAssertEqual(weather?.symbol, "cloud.rain.fill")
        XCTAssertEqual(weather.map { Weather.degrees($0.temperature) }, "19°")
        XCTAssertEqual(weather.map { Weather.degrees($0.low) }, "0°")
        XCTAssertNil(Weather(Data("{}".utf8)))
    }

    func testOnlyARoughPlaceIsSent() {
        let place = Weather.place(from: Data(#"{"results":[{"name":"Oslo","latitude":59.91273,"longitude":10.74609}]}"#.utf8))
        XCTAssertEqual(place?.name, "Oslo")
        let url = place.flatMap { Weather.url(for: $0, fahrenheit: false) }?.absoluteString ?? ""
        XCTAssertTrue(url.contains("latitude=59.9&longitude=10.7&"), url)
        XCTAssertNil(Weather.place(from: Data("{}".utf8)))
        XCTAssertNil(Weather.search("  "))
    }
}
