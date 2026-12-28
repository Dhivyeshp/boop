import XCTest
@testable import BoopCore

final class ClaudeLinkTests: XCTestCase {
    func testCarriesTheWholeQuestion() throws {
        for question in ["Hello there", "1+1=2 & why?", "#tag 50% é 🙂", "two\nlines"] {
            for (place, scheme) in [(ClaudeLink.Place.app, "claude"), (.browser, "https")] {
                let url = try XCTUnwrap(ClaudeLink.url(asking: " \(question)\n", in: place))
                XCTAssertEqual(url.scheme, scheme)
                XCTAssertEqual(url.host, "claude.ai")
                XCTAssertNil(url.fragment)
                let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
                XCTAssertEqual(items, [URLQueryItem(name: "q", value: question)])
                XCTAssertFalse(url.absoluteString.contains("+"))
            }
        }
    }

    func testNothingToAsk() {
        XCTAssertNil(ClaudeLink.url(asking: " \n", in: .app))
    }
}
