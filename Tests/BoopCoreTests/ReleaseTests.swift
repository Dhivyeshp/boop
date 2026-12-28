import XCTest
@testable import BoopCore

final class ReleaseTests: XCTestCase {
    let digest = String(repeating: "ab", count: 32)

    func answer(tag: String = "v0.4.0", url: String = "https://github.com/me/app/releases/download/v0.4.0/Boop.zip", digest: String? = nil, draft: Bool = false) -> Data {
        Data("""
        {"tag_name":"\(tag)","html_url":"https://github.com/me/app/releases/tag/v0.4.0","draft":\(draft),"prerelease":false,
         "assets":[{"name":"Boop.zip","browser_download_url":"\(url)","digest":"\(digest ?? "sha256:" + self.digest)"}]}
        """.utf8)
    }

    func testReadsTheAnswer() {
        let release = Release(answer(), repository: "me/app")
        XCTAssertEqual(release?.version, "0.4.0")
        XCTAssertEqual(release?.digest, digest)
    }

    func testRefusesAnythingOdd() {
        XCTAssertNil(Release(answer(tag: "nightly"), repository: "me/app"))
        XCTAssertNil(Release(answer(url: "https://example.com/Boop.zip"), repository: "me/app"))
        XCTAssertNil(Release(answer(), repository: "someone/else"))
        XCTAssertNil(Release(answer(digest: "md5:1"), repository: "me/app"))
        XCTAssertNil(Release(answer(draft: true), repository: "me/app"))
        XCTAssertNil(Release(Data("{}".utf8), repository: "me/app"))
    }

    func testComparesNumbersNotText() {
        XCTAssertTrue(Release.isNewer("0.10.0", than: "0.9.9"))
        XCTAssertFalse(Release.isNewer("0.3.0", than: "0.3.0"))
        XCTAssertFalse(Release.isNewer("0.2.9", than: "0.3.0"))
        XCTAssertFalse(Release.isNewer("x", than: "0.3.0"))
    }
}
