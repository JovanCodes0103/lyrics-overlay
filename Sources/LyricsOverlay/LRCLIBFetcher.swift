import Foundation

public struct LRCLIBFetcher: LyricsFetching {
    public let transport: any LyricTransport
    public init(transport: any LyricTransport = URLSessionTransport()) {
        self.transport = transport
    }

    private struct GetResponse: Decodable {
        let syncedLyrics: String?
        let plainLyrics: String?
    }

    public func fetch(artist: String, track: String) async -> LyricsResult {
        // shortcut: picks first search match; refine by duration match if wrong lyrics appear.
        do {
            // /api/get
            var getComp = URLComponents(string: "https://lrclib.net/api/get")!
            getComp.queryItems = [
                URLQueryItem(name: "artist_name", value: artist),
                URLQueryItem(name: "track_name", value: track),
            ]
            let (data, status) = try await transport.get(getComp.url!)
            if status == 200 {
                let resp = try JSONDecoder().decode(GetResponse.self, from: data)
                if let synced = resp.syncedLyrics {
                    return .synced(LRCParser.parse(synced))
                }
                if let plain = resp.plainLyrics {
                    return .plain(plain)
                }
            }
            // /api/search fallback
            var searchComp = URLComponents(string: "https://lrclib.net/api/search")!
            searchComp.queryItems = [
                URLQueryItem(name: "artist_name", value: artist),
                URLQueryItem(name: "track_name", value: track),
            ]
            let (sdata, sstatus) = try await transport.get(searchComp.url!)
            guard sstatus == 200 else { return .notFound }
            let arr = try JSONDecoder().decode([GetResponse].self, from: sdata)
            for item in arr {
                if let synced = item.syncedLyrics {
                    return .synced(LRCParser.parse(synced))
                }
            }
            for item in arr {
                if let plain = item.plainLyrics {
                    return .plain(plain)
                }
            }
            return .notFound
        } catch {
            return .notFound
        }
    }
}