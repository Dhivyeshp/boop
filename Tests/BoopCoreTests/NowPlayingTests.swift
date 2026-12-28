import XCTest
@testable import BoopCore

final class NowPlayingTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_000)

    func testScriptOutput() throws {
        let music = try XCTUnwrap(NowPlaying(player: .music, scriptOutput: "playing\nSong\nBand\nLP\n200,5\n12,25\n", now: now))
        XCTAssertEqual(music.duration, 200.5)
        XCTAssertEqual(music.position, 12.25)
        XCTAssertTrue(music.isPlaying)
        let spotify = try XCTUnwrap(NowPlaying(player: .spotify, scriptOutput: "paused\nSong\nBand\nLP\n200500\n12.25", now: now))
        XCTAssertEqual(spotify.duration, 200.5)
        XCTAssertFalse(spotify.isPlaying)
        XCTAssertNil(NowPlaying(player: .music, scriptOutput: "", now: now))
    }

    func testShuffleRepeatAndFavorite() throws {
        let music = try XCTUnwrap(NowPlaying(player: .music, scriptOutput: "playing\nS\nB\nL\n100\n1\ntrue\none\nfalse\n", now: now))
        XCTAssertEqual(music.isShuffling, true)
        XCTAssertEqual(music.repeatMode, .one)
        XCTAssertEqual(music.isFavorite, false)
        let spotify = try XCTUnwrap(NowPlaying(player: .spotify, scriptOutput: "playing\nS\nB\nL\n100\n1\nfalse\ntrue\n\n", now: now))
        XCTAssertEqual(spotify.isShuffling, false)
        XCTAssertEqual(spotify.repeatMode, .all)
        XCTAssertNil(spotify.isFavorite)
        let silent = try XCTUnwrap(NowPlaying(player: .music, scriptOutput: "playing\nS\nB\nL\n100\n1", now: now))
        XCTAssertNil(silent.isShuffling)
        XCTAssertNil(silent.repeatMode)
    }

    func testExtrasStayUntilAskedAgain() throws {
        let old = try XCTUnwrap(NowPlaying(player: .music, scriptOutput: "playing\nS\n\n\n100\n1\ntrue\nall\ntrue", now: now))
        var same = try XCTUnwrap(NowPlaying(player: .music, userInfo: ["Name": "S"], now: now))
        same.keepExtras(of: old)
        XCTAssertEqual(same.isShuffling, true)
        XCTAssertEqual(same.isFavorite, true)
        var other = try XCTUnwrap(NowPlaying(player: .music, userInfo: ["Name": "T"], now: now))
        other.keepExtras(of: old)
        XCTAssertEqual(other.repeatMode, .all)
        XCTAssertNil(other.isFavorite)
        var elsewhere = try XCTUnwrap(NowPlaying(player: .spotify, userInfo: ["Name": "S"], now: now))
        elsewhere.keepExtras(of: old)
        XCTAssertNil(elsewhere.isShuffling)
    }

    func testRepeatGoesRound() {
        XCTAssertEqual(RepeatMode.off.next(for: .music), .all)
        XCTAssertEqual(RepeatMode.all.next(for: .music), .one)
        XCTAssertEqual(RepeatMode.one.next(for: .music), .off)
        XCTAssertEqual(RepeatMode.all.next(for: .spotify), .off)
    }

    func testBroadcast() throws {
        let info: [AnyHashable: Any] = ["Name": "Song", "Artist": "Band", "Player State": "Playing", "Total Time": NSNumber(value: 90_000)]
        let song = try XCTUnwrap(NowPlaying(player: .music, userInfo: info, now: now))
        XCTAssertEqual(song.duration, 90)
        XCTAssertTrue(song.isPlaying)
        XCTAssertNil(NowPlaying(player: .music, userInfo: ["Player State": "Stopped"], now: now))
    }

    func testElapsedAdvancesOnlyWhilePlayingAndStopsAtTheEnd() throws {
        var song = try XCTUnwrap(NowPlaying(player: .music, scriptOutput: "playing\nS\nB\nL\n100\n90", now: now))
        XCTAssertEqual(song.elapsed(at: now.addingTimeInterval(5)), 95)
        XCTAssertEqual(song.elapsed(at: now.addingTimeInterval(50)), 100)
        song.isPlaying = false
        XCTAssertEqual(song.elapsed(at: now.addingTimeInterval(5)), 90)
    }

    func testClock() {
        XCTAssertEqual(NowPlaying.clock(65), "1:05")
        XCTAssertEqual(NowPlaying.clock(3_725), "1:02:05")
    }
}
