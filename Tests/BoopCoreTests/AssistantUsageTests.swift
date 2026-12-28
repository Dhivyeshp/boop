import XCTest
@testable import BoopCore

final class AssistantUsageTests: XCTestCase {
    func testAddsUpTodaysRepliesOnce() {
        func line(_ id: String, _ time: String) -> Substring {
            Substring(#"{"timestamp":"\#(time)","message":{"id":"\#(id)","usage":{"input_tokens":10,"output_tokens":5,"cache_read_input_tokens":900}}}"#)
        }
        var usage = AssistantUsage()
        let start = ISO8601DateFormatter().date(from: "2026-01-02T00:00:00Z")!
        usage.add(line: line("a", "2026-01-02T10:00:00.123Z"), since: start)
        usage.add(line: line("a", "2026-01-02T10:00:01.123Z"), since: start)
        usage.add(line: line("b", "2026-01-01T10:00:00Z"), since: start)
        usage.add(line: line("c", "2026-01-02T11:00:00Z"), since: start)
        usage.add(line: "not json with \"usage\"", since: start)
        XCTAssertEqual(usage.replies, 2)
        XCTAssertEqual(usage.tokens, 30)
    }

    func testShortNumbers() {
        XCTAssertEqual(AssistantUsage.short(950), "950")
        XCTAssertEqual(AssistantUsage.short(12_400), "12K")
        XCTAssertEqual(AssistantUsage.short(1_250_000), "1.2M")
    }
}
