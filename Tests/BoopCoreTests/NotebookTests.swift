import XCTest
@testable import BoopCore

final class NotebookTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000)

    private func book(_ texts: String...) -> Notebook {
        var book = Notebook(now: now)
        for text in texts {
            book.add(now: now)
            book.write(text, now: now)
        }
        return book
    }

    func testNewestFirstAndBlanksDoNotPileUp() {
        var book = book("one", "two")
        XCTAssertEqual(book.notes.map(\.text), ["two", "one"])
        book.add(now: now)
        book.add(now: now)
        XCTAssertEqual(book.notes.map(\.text), ["", "two", "one"])
        book.select(book.notes[2].id)
        XCTAssertEqual(book.notes.map(\.text), ["two", "one"])
        XCTAssertEqual(book.current.text, "one")
    }

    func testDeletingCanBeUndone() {
        var book = book("one", "two", "three")
        book.select(book.notes[1].id)
        book.removeCurrent(now: now)
        XCTAssertEqual(book.notes.map(\.text), ["three", "one"])
        XCTAssertEqual(book.current.text, "one")
        book.restore()
        XCTAssertEqual(book.notes.map(\.text), ["three", "two", "one"])
        XCTAssertEqual(book.current.text, "two")
        XCTAssertNil(book.removed)
    }

    func testDeletingTheLastOneLeavesABlank() {
        var book = book("only")
        book.removeCurrent(now: now)
        XCTAssertEqual(book.notes.count, 1)
        XCTAssertTrue(book.current.isBlank)
        book.restore()
        XCTAssertEqual(book.notes.map(\.text), ["only"])
    }

    func testSurvivesStoring() throws {
        var book = book("one", "zwei\nLinien 🙂")
        book.select(book.notes[1].id)
        let again = try Notebook(stored: book.stored(), now: now)
        XCTAssertEqual(again, book)
        XCTAssertTrue(try Notebook(stored: Notebook(now: now).stored(), now: now).current.isBlank)
        XCTAssertThrowsError(try Notebook(stored: Data("{\"notes\":[{".utf8), now: now))
    }

    func testTitles() {
        XCTAssertEqual(Note(text: "\n  \n  Groceries \nmilk", edited: now).title, "Groceries")
        XCTAssertEqual(Note(text: " \n", edited: now).title, "New note")
    }

    func testSearchAndAppend() {
        let now = Date(timeIntervalSince1970: 1_000)
        var book = Notebook(now: now)
        book.append("Oat milk", now: now)
        book.append("Lemons", now: now)
        XCTAssertEqual(book.current.text, "Oat milk\nLemons")
        book.add(now: now)
        book.append("Call the dentist", now: now)
        XCTAssertEqual(book.found("LEMONS milk").count, 1)
        XCTAssertEqual(book.found("").count, 2)
        XCTAssertTrue(book.found("nothing").isEmpty)
    }
}
