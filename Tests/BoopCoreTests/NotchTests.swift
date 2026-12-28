import XCTest
@testable import BoopCore

final class NotchTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_000)
    let macBook = NotchGeometry(screen: CGRect(x: 0, y: 0, width: 1512, height: 982),
                                topInset: 32, leftWidth: 663, rightWidth: 664)
    let external = NotchGeometry(screen: CGRect(x: 1512, y: 100, width: 1920, height: 1080),
                                 topInset: 0, leftWidth: nil, rightWidth: nil)

    func testNotchSizeComesFromTheMenuBarAreas() {
        XCTAssertTrue(macBook.hasNotch)
        XCTAssertEqual(macBook.notch, CGSize(width: 185, height: 32))
    }

    func testShapeHangsFromTheTopCenterOfItsOwnScreen() {
        let frame = external.frame(for: CGSize(width: 200, height: 50))
        XCTAssertEqual(frame.midX, 1512 + 960)
        XCTAssertEqual(frame.maxY, 1180)
    }

    func testPointerAgainstTheTopEdgeCounts() {
        XCTAssertTrue(macBook.isOverClosed(CGPoint(x: 756, y: 982), activity: .none))
        XCTAssertFalse(macBook.isOverClosed(CGPoint(x: 500, y: 982), activity: .none))
    }

    func testScreenWithoutNotchIsHiddenAndOpensOnlyFromTheEdge() {
        XCTAssertEqual(external.closedSize(for: .none).height, 0)
        XCTAssertGreaterThan(external.closedSize(for: .music).height, 0)
        XCTAssertTrue(external.isOverClosed(CGPoint(x: 2472, y: 1179), activity: .none))
        XCTAssertFalse(external.isOverClosed(CGPoint(x: 2472, y: 1165), activity: .none))
    }

    func testIdleFaceInTheMiddle() {
        var centered = macBook, plain = external
        XCTAssertEqual(centered.closedSize(for: .face).height, 32)
        centered.centersFace = true
        plain.centersFace = true
        XCTAssertEqual(centered.closedSize(for: .face), CGSize(width: 185, height: 52)) // room below the camera
        XCTAssertEqual(centered.closedSize(for: .music), macBook.closedSize(for: .music))
        XCTAssertEqual(plain.closedSize(for: .face), CGSize(width: 180, height: 28)) // no camera in the way
        XCTAssertTrue(centered.isOverChin(CGPoint(x: 756, y: 940), activity: .face))
        XCTAssertFalse(centered.isOverChin(CGPoint(x: 756, y: 970), activity: .face))
        XCTAssertFalse(centered.isOverChin(CGPoint(x: 756, y: 940), activity: .music))
    }

    func testDraggedFilesGetABiggerTarget() {
        let justBelow = CGPoint(x: 756, y: 982 - 32 - 15)
        XCTAssertFalse(macBook.isOverClosed(justBelow, activity: .none))
        XCTAssertTrue(macBook.isOverClosed(justBelow, activity: .none, margin: 20))
    }

    func testLowBatteryIsAnnouncedOncePerLevel() {
        XCTAssertTrue(BatteryWarning.isDue(from: 21, to: 20))
        XCTAssertFalse(BatteryWarning.isDue(from: 20, to: 19))
        XCTAssertTrue(BatteryWarning.isDue(from: 12, to: 9))
        XCTAssertFalse(BatteryWarning.isDue(from: 9, to: 21))
    }

    func testTransientCoversMusicThenGivesWay() {
        var arbiter = ActivityArbiter()
        arbiter.isMusicPlaying = true
        arbiter.show(.charging(percent: 80), for: 3, now: now)
        XCTAssertEqual(arbiter.current(at: now), .charging(percent: 80))
        XCTAssertEqual(arbiter.current(at: now.addingTimeInterval(3)), .music)
        arbiter.isMusicPlaying = false
        XCTAssertEqual(arbiter.current(at: now.addingTimeInterval(3)), .none)
    }

    func testDownloadsCoverMusicButNotATimer() {
        var arbiter = ActivityArbiter()
        arbiter.isMusicPlaying = true
        arbiter.download = .download(name: "film.mp4", size: "3 MB")
        XCTAssertEqual(arbiter.current(at: now), .download(name: "film.mp4", size: "3 MB"))
        arbiter.hasTimer = true
        XCTAssertEqual(arbiter.current(at: now), .timer)
    }

    func testQuietLeavesOnlyWhatMatters() {
        var arbiter = ActivityArbiter()
        (arbiter.isMusicPlaying, arbiter.hasFace, arbiter.isQuiet) = (true, true, true)
        arbiter.show(.headphones(name: "a"), for: 3, now: now)
        XCTAssertEqual(arbiter.current(at: now), .none)
        arbiter.show(.lowBattery(percent: 10), for: 3, now: now)
        XCTAssertEqual(arbiter.current(at: now), .lowBattery(percent: 10))
        arbiter.hasTimer = true
        XCTAssertEqual(arbiter.current(at: now.addingTimeInterval(4)), .timer)
    }

    func testLongMessagesStillFit() {
        let text = String(repeating: "a", count: 300)
        XCTAssertLessThan(macBook.closedSize(for: .notice(symbol: "bell", text: text)).width, NotchGeometry.windowSize.width - 20)
    }

    func testChargeDetail() {
        XCTAssertEqual(ChargeDetail.text(watts: 96, minutes: 65), "96 W, 1 h 5 min")
        XCTAssertEqual(ChargeDetail.text(watts: nil, minutes: 40), "40 min")
        XCTAssertEqual(ChargeDetail.text(watts: 0, minutes: 120), "2 h")
        XCTAssertNil(ChargeDetail.text(watts: nil, minutes: -1))
    }

    func testEveryOpenSizeFitsTheWindow() {
        let largest = NotchGeometry.openSize(.large, hasEvent: true)
        XCTAssertLessThan(largest.width, NotchGeometry.windowSize.width)
        XCTAssertLessThan(largest.height, NotchGeometry.windowSize.height)
        for size in NotchGeometry.Size.allCases {
            let mirror = NotchGeometry.mirrorSize(size, top: 38, margin: 20)
            XCTAssertGreaterThan(mirror.height, NotchGeometry.openSize(size, hasEvent: true).height + 90)
            XCTAssertLessThan(mirror.height, NotchGeometry.windowSize.height - 10)
        }
    }

    func testOpenNotchForgivesASmallSlip() {
        let geometry = NotchGeometry(screen: CGRect(x: 0, y: 0, width: 1512, height: 982), topInset: 32, leftWidth: 663, rightWidth: 664)
        let size = NotchGeometry.openSize()
        XCTAssertTrue(geometry.isOverOpen(CGPoint(x: 756, y: 982 - size.height - 20), size: size))
        XCTAssertFalse(geometry.isOverOpen(CGPoint(x: 756, y: 982 - size.height - 60), size: size))
    }

    func testHeadsUpBeforeAnEvent() {
        let start = Date(timeIntervalSince1970: 10_000)
        var arbiter = ActivityArbiter()
        arbiter.isMusicPlaying = true
        arbiter.eventStart = start
        XCTAssertEqual(arbiter.current(at: start.addingTimeInterval(-601)), .music)
        XCTAssertEqual(arbiter.current(at: start.addingTimeInterval(-600)), .event)
        XCTAssertEqual(arbiter.current(at: start.addingTimeInterval(59)), .event)
        XCTAssertEqual(arbiter.current(at: start.addingTimeInterval(60)), .music)
        XCTAssertEqual(HeadsUp.nextChange(for: start, at: start.addingTimeInterval(-700)), start.addingTimeInterval(-600))
        XCTAssertEqual(HeadsUp.nextChange(for: start, at: start), start.addingTimeInterval(60))
        XCTAssertNil(HeadsUp.nextChange(for: start, at: start.addingTimeInterval(60)))
    }
}
