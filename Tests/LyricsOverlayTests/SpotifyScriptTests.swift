import XCTest
@testable import LyricsOverlay

final class SpotifyScriptTests: XCTestCase {
    func testParsePlayingTrack() {
        let sep = SpotifyScript.separator
        let out = "wrong faces.\(sep)artist\(sep)56.6\(sep)180.0\(sep)playing"
        XCTAssertEqual(SpotifyScript.parse(out),
            .track(TrackSnapshot(name: "wrong faces.", artist: "artist", position: 56.6, duration: 180.0, isPlaying: true)))
    }
    func testParsePausedTrack() {
        let sep = SpotifyScript.separator
        let out = "song\(sep)art\(sep)10.0\(sep)200.0\(sep)paused"
        if case .track(let t) = SpotifyScript.parse(out) { XCTAssertFalse(t.isPlaying) } else { XCTFail() }
    }
    func testParseStopIsNoTrack() {
        XCTAssertEqual(SpotifyScript.parse("STOP"), .noTrack)
    }
    func testParseErrorDenied() {
        let sep = SpotifyScript.separator
        XCTAssertEqual(SpotifyScript.parse("ERR\(sep)Not authorized to send Apple events to Spotify. (-1743)"),
            .error("denied"))
    }
    func testParseErrorGeneric() {
        let sep = SpotifyScript.separator
        XCTAssertEqual(SpotifyScript.parse("ERR\(sep)boom"), .error("boom"))
    }
    func testParseEmptyIsNoTrack() {
        XCTAssertEqual(SpotifyScript.parse(""), .noTrack)
    }
    func testScriptSourceHasGuards() {
        let src = SpotifyScript.source()
        XCTAssertTrue(src.contains("player state"))
        XCTAssertTrue(src.contains("current track"))
        XCTAssertTrue(src.contains("try"))
    }
}