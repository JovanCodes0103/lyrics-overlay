import XCTest
@testable import LyricsOverlay

final class FakeFetcher: LyricsFetching, @unchecked Sendable {
    var result: LyricsResult = .notFound
    var delay: Duration = .zero
    private(set) var calls: [(artist: String, track: String)] = []

    func fetch(artist: String, track: String) async -> LyricsResult {
        calls.append((artist, track))
        if delay != .zero { try? await Task.sleep(for: delay) }
        return result
    }
}

@MainActor
final class LyricsStoreTests: XCTestCase {
    func testTickTrackLoadsLyrics() async throws {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let fetcher = FakeFetcher()
        fetcher.result = .synced([LyricLine(time: 0, text: "a"), LyricLine(time: 10, text: "b")])
        let store = LyricsStore(monitor: monitor, fetcher: fetcher)
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 5, duration: 20, isPlaying: true)))
        XCTAssertEqual(store.status, .loading)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(store.status, .ready)
        XCTAssertEqual(store.lyrics, .synced([LyricLine(time: 0, text: "a"), LyricLine(time: 10, text: "b")]))
        XCTAssertEqual(store.track?.name, "S")
    }

    func testNoTrackClearsLyrics() async throws {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let fetcher = FakeFetcher()
        fetcher.result = .synced([LyricLine(time: 0, text: "a")])
        let store = LyricsStore(monitor: monitor, fetcher: fetcher)
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 0, duration: 10, isPlaying: true)))
        try await Task.sleep(for: .milliseconds(50))
        store.tick(.noTrack)
        XCTAssertNil(store.track)
        XCTAssertEqual(store.lyrics, .notFound)
        XCTAssertEqual(store.status, .idle)
    }

    func testDeniedSetsStatus() {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let store = LyricsStore(monitor: monitor, fetcher: FakeFetcher())
        store.tick(.error("denied"))
        XCTAssertEqual(store.status, .denied)
        XCTAssertNil(store.track)
    }

    func testNotFoundKeepsTrackInfo() async throws {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let store = LyricsStore(monitor: monitor, fetcher: FakeFetcher())
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 0, duration: 10, isPlaying: true)))
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertNotNil(store.track)
        XCTAssertEqual(store.status, .noLyrics)
    }

    func testStaleFetchIgnored() async throws {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let fetcher = FakeFetcher()
        fetcher.result = .synced([LyricLine(time: 0, text: "old")])
        fetcher.delay = .milliseconds(200)
        let store = LyricsStore(monitor: monitor, fetcher: fetcher)
        store.tick(.track(TrackSnapshot(name: "Old", artist: "X", position: 0, duration: 10, isPlaying: true)))
        try await Task.sleep(for: .milliseconds(20))
        fetcher.delay = .zero
        fetcher.result = .synced([LyricLine(time: 0, text: "new")])
        store.tick(.track(TrackSnapshot(name: "New", artist: "Y", position: 0, duration: 10, isPlaying: true)))
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(store.track?.name, "New")
        if case .synced(let lines) = store.lyrics {
            XCTAssertEqual(lines.first?.text, "new")
        } else {
            XCTFail("expected synced new")
        }
    }

    func testCurrentIndexMidSong() {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let store = LyricsStore(monitor: monitor, fetcher: FakeFetcher())
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 12, duration: 30, isPlaying: true)))
        store.testSetLyrics(.synced([LyricLine(time: 0, text: "a"), LyricLine(time: 10, text: "b"), LyricLine(time: 20, text: "c")]))
        XCTAssertEqual(store.currentIndex, 1)
    }

    func testCurrentIndexBeforeFirst() {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let store = LyricsStore(monitor: monitor, fetcher: FakeFetcher())
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 0, duration: 30, isPlaying: true)))
        store.testSetLyrics(.synced([LyricLine(time: 5, text: "a"), LyricLine(time: 10, text: "b")]))
        XCTAssertNil(store.currentIndex)
    }

    func testProgressWithinLine() {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let store = LyricsStore(monitor: monitor, fetcher: FakeFetcher())
        let line = LyricLine(time: 10, text: "b")
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 12, duration: 30, isPlaying: true)))
        store.testSetLyrics(.synced([LyricLine(time: 0, text: "a"), line, LyricLine(time: 20, text: "c")]))
        XCTAssertEqual(store.progress(in: line), 0.2, accuracy: 0.01)
    }

    func testPausedDoesNotAdvanceIndex() {
        let monitor = SpotifyMonitor(interval: 999, runner: { _ in .noTrack })
        let store = LyricsStore(monitor: monitor, fetcher: FakeFetcher())
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 12, duration: 30, isPlaying: false)))
        store.testSetLyrics(.synced([LyricLine(time: 0, text: "a"), LyricLine(time: 10, text: "b"), LyricLine(time: 20, text: "c")]))
        XCTAssertEqual(store.currentIndex, 1)
        store.tick(.track(TrackSnapshot(name: "S", artist: "A", position: 12, duration: 30, isPlaying: false)))
        XCTAssertEqual(store.currentIndex, 1)
    }
}