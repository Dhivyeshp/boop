import XCTest
@testable import BoopCore

final class DownloadsTests: XCTestCase {
    func testNames() {
        XCTAssertEqual(Downloads.name(of: "film.mp4.crdownload"), "film.mp4")
        XCTAssertEqual(Downloads.name(of: "app.dmg.download"), "app.dmg")
        XCTAssertEqual(Downloads.name(of: "Unconfirmed 12345.crdownload"), "Download")
        XCTAssertNil(Downloads.name(of: "film.mp4"))
        XCTAssertNil(Downloads.name(of: ".part"))
    }

    func testSizes() {
        XCTAssertEqual(Downloads.size(532), "532 B")
        XCTAssertEqual(Downloads.size(34_400_000), "34 MB")
        XCTAssertEqual(Downloads.size(999_999), "1 MB")
        XCTAssertEqual(Downloads.size(1_250_000_000), "1.2 GB")
    }

    func testOnlyArrivedOnesAreFinished() {
        XCTAssertEqual(Downloads.finished(before: ["a", "b", "c"], now: ["c"], files: ["a", "z"]), ["a"])
    }
}
