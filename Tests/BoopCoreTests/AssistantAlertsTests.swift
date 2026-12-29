import XCTest
@testable import BoopCore

final class AssistantAlertsTests: XCTestCase {
    private func parsed(_ data: Data) throws -> NSDictionary { try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? NSDictionary) }

    func testReadsTheLinkEachHookOpens() throws {
        for news in AssistantNews.allCases {
            let link = try XCTUnwrap(news.command.split(separator: "\"").first { $0.hasPrefix("boop:") })
            XCTAssertEqual(AssistantNews(try XCTUnwrap(URL(string: String(link)))), news)
        }
        for wrong in ["boop://claude", "boop://claude?did=quit", "boop://show?did=finish", "http://claude?did=finish"] {
            XCTAssertNil(AssistantNews(URL(string: wrong)!), wrong)
        }
    }

    func testStartsAFileThatIsNotThere() throws {
        for nothing in [nil, Data(), Data("\n ".utf8)] {
            var hooks = try AssistantHooks(nothing)
            XCTAssertFalse(hooks.isOn)
            hooks.set(true)
            XCTAssertTrue(try AssistantHooks(hooks.written()).isOn)
        }
    }

    func testLeavesEverythingElseAlone() throws {
        let before = Data(#"""
        {"model": "opus", "permissions": {"allow": ["Bash(ls /tmp/*)"]}, "count": 3, "off": false,
         "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "say done"}]}], "PreToolUse": [{"matcher": "Bash", "hooks": []}], "SessionStart": []}}
        """#.utf8)
        var hooks = try AssistantHooks(before)
        hooks.set(true)
        hooks.set(true) // twice adds nothing
        let on = try parsed(hooks.written())
        let events = try XCTUnwrap(on["hooks"] as? [String: [[String: Any]]])
        XCTAssertEqual(events["Stop"]?.count, 2)
        XCTAssertEqual(events["PreToolUse"]?.count, 2)
        XCTAssertEqual(events["PreToolUse"]?.last?["matcher"] as? String, "AskUserQuestion")
        XCTAssertEqual(events["Notification"]?.count, 1)
        XCTAssertTrue(hooks.isOn)
        hooks.set(false)
        XCTAssertFalse(hooks.isOn)
        XCTAssertEqual(try parsed(hooks.written()), try parsed(before))
    }

    func testTakesOutOnlyItsOwnFromAGroupItShares() throws {
        var hooks = try AssistantHooks(Data(#"{"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "open boop://claude?old"}, {"type": "command", "command": "say done"}]}]}}"#.utf8))
        hooks.set(false)
        XCTAssertEqual(try parsed(hooks.written()), try parsed(Data(#"{"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "say done"}]}]}}"#.utf8)))
    }

    func testKeepsAwayFromWhatItDoesNotUnderstand() {
        for wrong in ["{", "[]", "// note\n{}", #"{"hooks": []}"#, #"{"hooks": {"Stop": "say done"}}"#] {
            XCTAssertThrowsError(try AssistantHooks(Data(wrong.utf8)), wrong)
        }
    }
}
