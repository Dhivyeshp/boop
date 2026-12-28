import XCTest
@testable import BoopCore

final class ClipHistoryTests: XCTestCase {
    func testNewestFirstWithoutRepeats() {
        var history = ClipHistory()
        history.add(.text("a"))
        history.add(.text("b"))
        history.add(.text("a"))
        XCTAssertEqual(history.clips.map(\.title), ["a", "b"])
    }

    func testKeepsOnlyTheLatest() {
        var history = ClipHistory()
        for n in 0..<(ClipHistory.limit + 5) { history.add(.text("\(n)")) }
        XCTAssertEqual(history.clips.count, ClipHistory.limit)
        XCTAssertEqual(history.clips.first?.title, "\(ClipHistory.limit + 4)")
    }

    func testSkipsBlankAndHugeThings() {
        var history = ClipHistory()
        history.add(.text(" \n"))
        history.add(.files([]))
        history.add(.text(String(repeating: "x", count: ClipHistory.maxTextLength + 1)))
        history.add(.image(Data(count: ClipHistory.maxImageBytes + 1)))
        XCTAssertTrue(history.clips.isEmpty)
    }

    func testRemoveClearAndMissingFiles() {
        var history = ClipHistory()
        let here = URL(fileURLWithPath: "/here"), gone = URL(fileURLWithPath: "/gone")
        history.add(.files([here]))
        history.add(.files([here, gone]))
        history.add(.text("a"))
        history.removeMissingFiles { $0 == here }
        XCTAssertEqual(history.clips.map(\.title), ["a", "here"])
        history.remove(history.clips[0].id)
        XCTAssertEqual(history.clips.map(\.title), ["here"])
        history.clear()
        XCTAssertTrue(history.clips.isEmpty)
    }

    func testPinnedOnesStayInFront() {
        var history = ClipHistory()
        for text in ["a", "b", "c"] { history.add(.text(text)) }
        history.togglePin(history.clips[2].id)
        XCTAssertEqual(history.clips.map(\.title), ["a", "c", "b"])
        history.add(.text("d"))
        history.add(.text("a"))
        XCTAssertEqual(history.clips.map(\.title), ["a", "d", "c", "b"])
        history.clear()
        XCTAssertEqual(history.clips.map(\.title), ["a"])
        history.togglePin(history.clips[0].id)
        history.clear()
        XCTAssertTrue(history.clips.isEmpty)
    }

    func testSearchNeedsEveryWord() {
        let clip = Clip(.text("Bring the blue Notebook"))
        XCTAssertTrue(clip.matches("notebook blue"))
        XCTAssertTrue(clip.matches(""))
        XCTAssertFalse(clip.matches("blue pen"))
        XCTAssertTrue(Clip(.files([URL(fileURLWithPath: "/tmp/Report.pdf")])).matches("report"))
    }

    func testComesBackFromDiskWithoutPictures() throws {
        var history = ClipHistory()
        history.add(.image(Data([1])))
        history.add(.files([URL(fileURLWithPath: "/a.txt")]))
        history.add(.text("a"))
        history.togglePin(history.clips[1].id)
        let back = try ClipHistory(stored: history.stored())
        XCTAssertEqual(back.clips.map(\.title), ["a.txt", "a"])
        XCTAssertTrue(back.clips[0].isPinned)
        XCTAssertThrowsError(try ClipHistory(stored: Data("x".utf8)))
    }

    func testTitlesAndLinks() {
        XCTAssertEqual(Clip(.files([URL(fileURLWithPath: "/a.txt"), URL(fileURLWithPath: "/b.txt")])).title, "a.txt + 1")
        XCTAssertEqual(Clip(.text("https://example.com/page?x=1\n")).title, "example.com")
        XCTAssertNil(Clip(.text("see https://example.com")).link)
        XCTAssertNil(Clip(.text("note: hello")).link)
    }

    func testPasswordManagersAreLeftAlone() {
        XCTAssertTrue(ClipHistory.isPrivate(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        XCTAssertFalse(ClipHistory.isPrivate(types: ["public.utf8-plain-text"]))
    }
}
