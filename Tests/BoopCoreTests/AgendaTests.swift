import XCTest
@testable import BoopCore

final class AgendaTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 100_000)

    func event(_ title: String, _ from: Double, _ to: Double, allDay: Bool = false) -> UpcomingEvent {
        UpcomingEvent(title: title, start: now.addingTimeInterval(from * 60), end: now.addingTimeInterval(to * 60), isAllDay: allDay)
    }

    func testCountsWhatIsLeft() {
        let agenda = Agenda([event("later", 60, 90), event("over", -60, -30), event("on now", -10, 10), event("holiday", -500, 900, allDay: true)])
        XCTAssertEqual(agenda.left(at: now).map(\.title), ["on now", "later"])
        XCTAssertEqual(agenda.summary(at: now), "2 events left")
        XCTAssertEqual(agenda.summary(at: now.addingTimeInterval(50 * 60)), "1 event left")
        XCTAssertEqual(agenda.summary(at: now.addingTimeInterval(500 * 60)), "Done for the day")
        XCTAssertEqual(Agenda().summary(at: now), "Nothing planned")
        XCTAssertEqual(agenda.allDay.count, 1)
    }

    func testTasksWithoutADateComeLast() {
        let tasks = TaskItem.sorted([.init(id: "1", title: "b", due: nil), .init(id: "2", title: "z", due: now), .init(id: "3", title: "a", due: nil)])
        XCTAssertEqual(tasks.map(\.id), ["2", "3", "1"])
    }
}
