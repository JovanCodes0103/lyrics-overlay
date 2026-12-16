import XCTest
@testable import LyricsOverlay

final class StubTransport: LyricTransport, @unchecked Sendable {
    var responses: [(data: Data, status: Int)] = []
    private(set) var urls: [URL] = []
    func get(_ url: URL) async throws -> (data: Data, status: Int) {
        urls.append(url)
        return responses.removeFirst()
    }
}

final class LRCLIBFetcherTests: XCTestCase {
    func testGetReturnsSynced() async throws {
        let stub = StubTransport()
        let json = #"{"syncedLyrics":"[00:01.00]hi","plainLyrics":null}"#
        stub.responses = [(json.data(using: .utf8)!, 200)]
        let f = LRCLIBFetcher(transport: stub)
        let result = await f.fetch(artist: "A B", track: "T S")
        XCTAssertEqual(result, .synced([LyricLine(time: 1.0, text: "hi")]))
        XCTAssertEqual(stub.urls.count, 1)
        XCTAssertTrue(stub.urls[0].absoluteString.contains("/api/get"))
        XCTAssertTrue(stub.urls[0].absoluteString.contains("artist_name="))
        XCTAssertTrue(stub.urls[0].absoluteString.contains("track_name="))
    }
    func testGet404FallsBackToSearch() async throws {
        let stub = StubTransport()
        let json = #"[{"syncedLyrics":"[00:02.00]yo","plainLyrics":null}]"#
        stub.responses = [(Data(), 404), (json.data(using: .utf8)!, 200)]
        let f = LRCLIBFetcher(transport: stub)
        let result = await f.fetch(artist: "A", track: "T")
        XCTAssertEqual(result, .synced([LyricLine(time: 2.0, text: "yo")]))
        XCTAssertEqual(stub.urls.count, 2)
        XCTAssertTrue(stub.urls[1].absoluteString.contains("/api/search"))
    }
    func testSearchMissReturnsPlain() async throws {
        let stub = StubTransport()
        let json = #"[{"syncedLyrics":null,"plainLyrics":"line1\nline2"}]"#
        stub.responses = [(Data(), 404), (json.data(using: .utf8)!, 200)]
        let f = LRCLIBFetcher(transport: stub)
        let result = await f.fetch(artist: "A", track: "T")
        XCTAssertEqual(result, .plain("line1\nline2"))
    }
    func testFetch404IsNotFound() async throws {
        let stub = StubTransport()
        stub.responses = [(Data(), 404), (Data(), 404)]
        let f = LRCLIBFetcher(transport: stub)
        let result = await f.fetch(artist: "A", track: "T")
        XCTAssertEqual(result, .notFound)
    }
    func testTransportThrowIsNotFound() async throws {
        struct ThrowingTransport: LyricTransport {
            func get(_ url: URL) async throws -> (data: Data, status: Int) { throw URLError(.notConnectedToInternet) }
        }
        let f = LRCLIBFetcher(transport: ThrowingTransport())
        let result = await f.fetch(artist: "A", track: "T")
        XCTAssertEqual(result, .notFound)
    }
}