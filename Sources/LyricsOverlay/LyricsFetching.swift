import Foundation

public protocol LyricTransport: Sendable {
    func get(_ url: URL) async throws -> (data: Data, status: Int)
}

public struct URLSessionTransport: LyricTransport {
    public init() {}
    public func get(_ url: URL) async throws -> (data: Data, status: Int) {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 6
        cfg.timeoutIntervalForResource = 6
        let session = URLSession(configuration: cfg)
        let (data, response) = try await session.data(from: url)
        let http = response as? HTTPURLResponse
        return (data, http?.statusCode ?? 0)
    }
}

public protocol LyricsFetching: Sendable {
    func fetch(artist: String, track: String) async -> LyricsResult
}