import XCTest
@testable import BoopCore

final class LiveTaskTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000)
    private func url(_ text: String) -> URL { URL(string: text)! }

    func testStartsAndFinishes() {
        var tasks = LiveTasks()
        let build = LiveTask(name: "npm run", shell: 42, start: now)
        XCTAssertEqual(tasks.take(url("boop://start?shell=42&name=6e706d2072756e"), now: now), .started(build))
        XCTAssertEqual(tasks.running, [build])
        XCTAssertNil(tasks.take(url("boop://finish?shell=7&code=0"), now: now))
        XCTAssertEqual(tasks.take(url("boop://finish?shell=42&code=2"), now: now), .finished(build, worked: false))
        XCTAssertEqual(LiveTasks.Change.finished(build, worked: false).text, "Failed: npm run")
        XCTAssertTrue(tasks.running.isEmpty)
    }

    func testOneForEachShell() {
        var tasks = LiveTasks()
        for (shell, name) in [(5, "61"), (6, "62"), (5, "63")] { _ = tasks.take(url("boop://start?shell=\(shell)&name=\(name)"), now: now) }
        XCTAssertEqual(tasks.running.map(\.name), ["b", "c"])
        tasks.remove(shell: 5)
        XCTAssertEqual(tasks.running.map(\.name), ["b"])
    }

    func testIgnoresNonsense() {
        var tasks = LiveTasks()
        for wrong in ["boop://start?shell=1&name=61", "boop://start?shell=x&name=61", "boop://start?shell=5&name=6", "boop://start?shell=5&name=zz",
                      "boop://start?shell=5&name=20", "boop://start?shell=5", "http://start?shell=5&name=61", "boop://show?text=a"] {
            XCTAssertNil(tasks.take(url(wrong), now: now), wrong)
        }
    }

    func testLabel() {
        XCTAssertEqual([0, 42, 65, 3_909].map { LiveTask.label(from: now, to: now.addingTimeInterval($0)) }, ["0:00", "0:42", "1:05", "1:05:09"])
    }

    func testTheGuideSaysTheSame() throws {
        let guide = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../docs/SCRIPTS.md")
        XCTAssertTrue(try String(contentsOf: guide, encoding: .utf8).contains(LiveTask.setup))
    }

    func testARunningCommandCoversMusicButNotATimer() {
        var arbiter = ActivityArbiter()
        arbiter.isMusicPlaying = true
        arbiter.task = .task(name: "make", start: now)
        XCTAssertEqual(arbiter.current(at: now), .task(name: "make", start: now))
        arbiter.hasTimer = true
        XCTAssertEqual(arbiter.current(at: now), .timer)
        (arbiter.hasTimer, arbiter.isQuiet) = (false, true)
        XCTAssertEqual(arbiter.current(at: now), .none)
    }
}
