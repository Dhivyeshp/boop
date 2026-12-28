import XCTest
@testable import BoopCore

final class ClaudeRequestTests: XCTestCase {
    func testBody() throws {
        var chat = Conversation()
        XCTAssertTrue(chat.ask("Hi"))
        let body = try ClaudeRequest.body(for: chat)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["stream"] as? Bool, true)
        XCTAssertEqual(json["max_tokens"] as? Int, 16_000)
        XCTAssertEqual(json["fallbacks"] as? String, "default")
        XCTAssertEqual(json["output_config"] as? [String: String], ["effort": "low"])
        XCTAssertEqual(json["messages"] as? [[String: String]], [["role": "user", "content": "Hi"]])
        XCTAssertNotNil(json["model"])
        XCTAssertNotNil(json["system"])
    }

    func testCleansPastedKeys() {
        XCTAssertEqual(ClaudeRequest.cleanKey(" sk-ant-api03-aB_9\n"), "sk-ant-api03-aB_9")
        for text in ["", "hello", "sk-other", "sk-ant-a b", "sk-ant-a\nx-other: 1"] { XCTAssertNil(ClaudeRequest.cleanKey(text), text) }
    }
}
