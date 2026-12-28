import XCTest
@testable import BoopCore

final class LyricsTests: XCTestCase {
    func testFindsTheLineBeingSung() {
        let lyrics = Lyrics("[ar:Someone]\n[00:10.50] First\n[00:20.00][01:00.00] Again\n[00:30.00]\n")
        XCTAssertNil(lyrics?.line(at: 5))
        XCTAssertEqual(lyrics?.line(at: 12), "First")
        XCTAssertEqual(lyrics?.line(at: 25), "Again")
        XCTAssertNil(lyrics?.line(at: 40))
        XCTAssertEqual(lyrics?.line(at: 90), "Again")
    }

    func testPlainTextIsNotEnough() {
        XCTAssertNil(Lyrics("Just words\nwithout times"))
        XCTAssertNil(Lyrics.parse(Data(#"{"syncedLyrics":null}"#.utf8)))
        XCTAssertNotNil(Lyrics.parse(Data(#"{"syncedLyrics":"[00:01.00] Hi"}"#.utf8)))
    }

    func testAsksAboutTheRightSong() {
        let song = NowPlaying(player: .music, scriptOutput: "playing\nA + B\nX & Y\nAlbum\n214\n83\ntrue\noff\ntrue", now: Date())!
        XCTAssertEqual(Lyrics.url(for: song)?.absoluteString, "https://lrclib.net/api/get?track_name=A%20%2B%20B&artist_name=X%20%26%20Y&duration=214")
    }
}
