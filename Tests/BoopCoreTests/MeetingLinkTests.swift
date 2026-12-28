import XCTest
@testable import BoopCore

final class MeetingLinkTests: XCTestCase {
    func testFindsTheCallAmongOtherLinks() {
        let notes = "Agenda: https://example.com/doc\nJoin <https://us02web.zoom.us/j/123456?pwd=a&amp;b=c>."
        XCTAssertEqual(MeetingLink.find(in: [nil, "Room 4", notes])?.absoluteString, "https://us02web.zoom.us/j/123456?pwd=a&b=c")
        XCTAssertEqual(MeetingLink.find(in: ["(https://meet.google.com/abc-defg-hij)"])?.host, "meet.google.com")
    }

    func testIgnoresLookalikes() {
        for text in ["https://zoom.us.example.com/j/1", "https://notzoom.us/j/1", "http://zoom.us/j/1", "https://zoom.us/pricing", "https://meet.google.com/"] {
            XCTAssertNil(MeetingLink.find(in: [text]), text)
        }
    }
}
