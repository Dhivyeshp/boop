import XCTest
@testable import BoopCore

final class FileFixTests: XCTestCase {
    private func files(_ names: String...) -> [URL] { names.map { URL(fileURLWithPath: "/tmp/\($0)") } }

    func testOffersWhatFits() {
        XCTAssertEqual(FileFix.fitting(files("a.HEIC")), [.shrink, .jpg, .pdf, .zip])
        XCTAssertEqual(FileFix.fitting(files("a.jpg")), [.shrink, .pdf, .zip])
        XCTAssertEqual(FileFix.fitting(files("a.jpg", "b.png")), [.shrink, .jpg, .pdf, .zip])
        XCTAssertEqual(FileFix.fitting(files("a.mov")), [.shrink, .zip])
        XCTAssertEqual(FileFix.fitting(files("a.mov", "b.png")), [.shrink, .zip])
        XCTAssertEqual(FileFix.fitting(files("a.docx", "folder")), [.zip])
        XCTAssertEqual(FileFix.fitting(files("a.zip")), [])
        XCTAssertEqual(FileFix.fitting([]), [])
    }

    func testNames() {
        let file = files("My photo.v2.heic")[0]
        XCTAssertEqual(FileFix.name(for: file, ending: "jpg"), "My photo.v2.jpg")
        XCTAssertEqual(FileFix.name(for: file, ending: "jpg", note: " small"), "My photo.v2 small.jpg")
        XCTAssertEqual(FileFix.name(for: file, ending: "jpg", taken: ["my photo.v2.JPG", "My photo.v2 2.jpg"]), "My photo.v2 3.jpg")
    }

    func testSaysHowMuchSmaller() {
        XCTAssertEqual(FileFix.saving(from: 1_000, to: 280), "72% smaller")
        XCTAssertEqual(FileFix.saving(from: 1_000_000, to: 1), "99% smaller")
        XCTAssertNil(FileFix.saving(from: 1_000, to: 990))
        XCTAssertNil(FileFix.saving(from: 1_000, to: 2_000))
        XCTAssertNil(FileFix.saving(from: 0, to: 0))
    }
}
