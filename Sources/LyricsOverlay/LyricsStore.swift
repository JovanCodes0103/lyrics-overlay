import Foundation

public enum StoreStatus: Equatable, Sendable {
    case idle
    case loading
    case ready
    case denied
    case noLyrics
}

/// Orchestrates SpotifyMonitor + LyricsFetching into publishable UI state.
/// The owning AppDelegate calls `tick(_:)` on each monitor poll; the store
/// triggers a fetch on track change and computes the synced-line index and
/// intra-line progress from player position.
@MainActor
public final class LyricsStore: ObservableObject {
    @Published public private(set) var track: TrackSnapshot?
    @Published public private(set) var lyrics: LyricsResult = .notFound
    @Published public private(set) var status: StoreStatus = .idle

    private let fetcher: any LyricsFetching
    private var lastFetchedKey: (String, String)?
    private var currentToken = UUID()

    public init(monitor: SpotifyMonitor, fetcher: any LyricsFetching) {
        self.fetcher = fetcher
    }

    // MARK: - feed

    public func tick(_ event: SpotifyEvent) {
        switch event {
        case .track(let t):
            let key = (t.name, t.artist)
            if lastFetchedKey == nil || lastFetchedKey! != key {
                lastFetchedKey = key
                track = t
                lyrics = .notFound
                status = .loading
                let token = currentToken // capture before bumping
                Task { [weak self] in
                    let result = await self?.fetcher.fetch(artist: key.1, track: key.0) ?? .notFound
                    await MainActor.run {
                        guard let self, self.currentToken == token else { return }
                        self.lyrics = result
                        self.status = result == .notFound ? .noLyrics : .ready
                    }
                }
            } else {
                track = t  // same track, update position only
            }

        case .noTrack:
            currentToken = UUID()
            lastFetchedKey = nil
            track = nil
            lyrics = .notFound
            status = .idle

        case .error(let msg):
            currentToken = UUID()
            lastFetchedKey = nil
            track = nil
            lyrics = .notFound
            if msg == "denied" {
                status = .denied
            }
            // generic script errors leave status as idle
        }
    }

    // MARK: - sync helpers

    /// Index of the synced lyric line whose `time <= track.position < nextLine.time`.
    /// Returns `nil` when before the first line, no synced lyrics, or no track.
    public var currentIndex: Int? {
        guard case .synced(let lines) = lyrics,
              let pos = track?.position else { return nil }
        return lines.lastIndex { $0.time <= pos }
    }

    /// Test-only: inject lyrics directly, bypassing the async fetch pipeline.
    public func testSetLyrics(_ result: LyricsResult, track: TrackSnapshot? = nil) {
        self.lyrics = result
        self.status = if case .notFound = result { .noLyrics } else { .ready }
        if let t = track { self.track = t }
    }

    /// 0…1 progress through `line` based on `track.position`.
    public func progress(in line: LyricLine) -> Double {
        guard case .synced(let lines) = lyrics,
              let pos = track?.position,
              let i = lines.firstIndex(of: line),
              pos >= line.time else { return 0 }
        let start = line.time
        let end: Double = if i + 1 < lines.count {
            lines[i + 1].time
        } else {
            track?.duration ?? (start + 1)
        }
        guard end > start else { return 1 }
        return min(max((pos - start) / (end - start), 0), 1)
    }
}