import XCTest
@testable import BoopCore

final class ChatTests: XCTestCase {
    private func answered(_ question: String, _ events: [ClaudeStream.Event]) -> Conversation {
        var chat = Conversation()
        XCTAssertTrue(chat.ask(question))
        events.forEach { chat.receive($0) }
        return chat
    }

    // MARK: Stream

    func testReadsAWholeAnswer() {
        let lines = """
            event: message_start
            data: {"type":"message_start","message":{"id":"msg_1","type":"message","content":[]}}
            data: {"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":""}}
            data: {"type":"content_block_delta","index":0,"delta":{"type":"signature_delta","signature":"abc"}}
            data: {"type":"content_block_start","index":1,"content_block":{"type":"text","text":""}}
            event: ping
            data: {"type": "ping"}
            data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"Hel"}}
            data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"lo \\u00e9\\n"}}
            data: {"type":"content_block_stop","index":1}
            data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":12}}
            data: {"type":"message_stop"}
            """
        XCTAssertEqual(lines.split(separator: "\n").compactMap { ClaudeStream.event(in: String($0)) },
                       [.text("Hel"), .text("lo é\n"), .finished])
    }

    func testReadsOtherEndings() {
        func ending(_ reason: String) -> ClaudeStream.Event? {
            ClaudeStream.event(in: #"data: {"type":"message_delta","delta":{"stop_reason":"\#(reason)"}}"#)
        }
        XCTAssertEqual(ending("max_tokens"), .cutOff)
        XCTAssertEqual(ending("refusal"), .refused)
        XCTAssertEqual(ending("something_new"), .finished)
        XCTAssertEqual(ClaudeStream.event(in: #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#), .failed(.busy))
        XCTAssertEqual(ClaudeStream.event(in: #"data: {"type":"error","error":{"type":"new_error","message":"Oh no"}}"#), .failed(.other("Oh no")))
    }

    func testIgnoresNoise() {
        for line in ["", ": comment", "data:", "data: {broken", #"data: {"type":"brand_new"}"#] {
            XCTAssertNil(ClaudeStream.event(in: line), line)
        }
    }

    // MARK: Conversation

    func testRemembersEarlierTurns() {
        var chat = answered(" Hi\n", [.text("Hel"), .text("lo"), .finished])
        XCTAssertFalse(chat.isAnswering)
        XCTAssertTrue(chat.ask("And you?"))
        XCTAssertEqual(chat.messages, [.init(role: "user", content: "Hi"), .init(role: "assistant", content: "Hello"),
                                       .init(role: "user", content: "And you?")])
    }

    func testOneQuestionAtATime() {
        var chat = Conversation()
        XCTAssertFalse(chat.ask("  \n"))
        XCTAssertTrue(chat.ask("One"))
        XCTAssertFalse(chat.ask("Two"))
    }

    func testRefusalDropsWhatHadArrived() {
        var chat = answered("Hm", [.text("Half an"), .refused])
        XCTAssertEqual(chat.turns[0].answer, "")
        XCTAssertEqual(chat.turns[0].state, .refused)
        XCTAssertTrue(chat.ask("Something else"))
        XCTAssertEqual(chat.messages.map(\.content), ["Something else"])
    }

    func testFailureCanBeRetriedInPlace() {
        var chat = answered("Hi", [.text("Hel"), .failed(.interrupted)])
        XCTAssertTrue(chat.retry())
        XCTAssertEqual(chat.turns.map(\.question), ["Hi"])
        XCTAssertEqual(chat.turns[0].answer, "")
        chat.receive(.finished)
        XCTAssertFalse(chat.retry())
    }

    func testStoppingKeepsTheStart() {
        var chat = answered("Count", [.text("1, 2")])
        chat.stop()
        chat.receive(.text(", 3")) // arrives late
        XCTAssertEqual(chat.turns[0].answer, "1, 2")
        XCTAssertTrue(chat.ask("Go on"))
        XCTAssertEqual(chat.messages.count, 3)
    }

    func testStoppingBeforeAnyTextIsNotSentAgain() {
        var chat = answered("Count", [])
        chat.stop()
        XCTAssertTrue(chat.ask("Hi"))
        XCTAssertEqual(chat.messages.map(\.content), ["Hi"])
    }

    func testProblems() {
        let body = Data(#"{"type":"error","error":{"type":"invalid_request_error","message":"Too long"},"request_id":"r"}"#.utf8)
        XCTAssertEqual(ChatProblem(status: 400, body: body), .other("Too long"))
        XCTAssertEqual(ChatProblem(status: 401, body: body), .badKey)
        XCTAssertEqual(ChatProblem(status: 529, body: Data()), .busy)
        XCTAssertEqual(ChatProblem(status: 418, body: Data("<html>".utf8)), .other("Something went wrong (error 418)."))
    }
}
