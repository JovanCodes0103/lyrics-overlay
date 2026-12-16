import XCTest
@testable import LyricsOverlay

final class LRCParserTests: XCTestCase {
    func testParsesSingleLine() {
        let lines = LRCParser.parse("[00:12.34]hello world")
        XCTAssertEqual(lines, [LyricLine(time: 12.34, text: "hello world")])
    }
    func testMultipleTimestampsSameText() {
        let lines = LRCParser.parse("[00:01.00][00:05.50]repeat")
        XCTAssertEqual(lines.map(\.time), [1.0, 5.5])
        XCTAssertEqual(Set(lines.map(\.text)), ["repeat"])
    }
    func testSortsByTimeAndTrims() {
        let lines = LRCParser.parse("[00:20.00]  later  \n[00:10.00]earlier")
        XCTAssertEqual(lines.map(\.time), [10.0, 20.0])
        XCTAssertEqual(lines[1].text, "later")
    }
    func testIgnoresMetadataTags() {
        let lines = LRCParser.parse("[ti:Title]\n[ar:Artist]\n[00:00.00]first")
        XCTAssertEqual(lines.count, 1)
    }
    func testEmptyInput() {
        XCTAssertEqual(LRCParser.parse(""), [])
    }
}