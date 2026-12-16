public struct LyricLine: Equatable, Sendable {
    public let time: Double      // seconds
    public let text: String
    public init(time: Double, text: String) {
        self.time = time
        self.text = text
    }
}

public struct TrackSnapshot: Equatable, Sendable {
    public let name: String
    public let artist: String
    public let position: Double
    public let duration: Double
    public let isPlaying: Bool
    public init(name: String, artist: String, position: Double, duration: Double, isPlaying: Bool) {
        self.name = name
        self.artist = artist
        self.position = position
        self.duration = duration
        self.isPlaying = isPlaying
    }
}

public enum LyricsResult: Equatable, Sendable {
    case synced([LyricLine])
    case plain(String)   // unsynced fallback text
    case notFound
}