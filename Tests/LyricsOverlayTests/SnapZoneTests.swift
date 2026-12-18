import XCTest
import AppKit
@testable import LyricsOverlay

final class SnapZoneTests: XCTestCase {
    let f = NSRect(x: 0, y: 0, width: 1440, height: 900)
    let size = NSSize(width: 720, height: 130)

    func testInteriorHasNoZone() {
        XCTAssertNil(snapZone(at: NSPoint(x: 700, y: 450), in: f))
    }

    func testEdges() {
        XCTAssertEqual(snapZone(at: NSPoint(x: 5, y: 450), in: f), .left)
        XCTAssertEqual(snapZone(at: NSPoint(x: 1435, y: 450), in: f), .right)
        XCTAssertEqual(snapZone(at: NSPoint(x: 700, y: 895), in: f), .top)
        XCTAssertEqual(snapZone(at: NSPoint(x: 700, y: 5), in: f), .bottom)
    }

    func testCornersWinOverEdges() {
        XCTAssertEqual(snapZone(at: NSPoint(x: 5, y: 895), in: f), .topLeft)
        XCTAssertEqual(snapZone(at: NSPoint(x: 1435, y: 895), in: f), .topRight)
        XCTAssertEqual(snapZone(at: NSPoint(x: 5, y: 5), in: f), .bottomLeft)
        XCTAssertEqual(snapZone(at: NSPoint(x: 1435, y: 5), in: f), .bottomRight)
    }

    func testEveryAnchorKeepsPanelOnScreen() {
        let zones: [SnapZone] = [.left, .right, .top, .bottom, .topLeft, .topRight, .bottomLeft, .bottomRight]
        for z in zones {
            let rect = NSRect(origin: snapAnchor(for: z, size: size, in: f), size: size)
            XCTAssertTrue(f.contains(rect), "\(z) put panel off screen: \(rect)")
        }
    }

    func testLeftAnchorIsVerticallyCentered() {
        let o = snapAnchor(for: .left, size: size, in: f)
        XCTAssertEqual(o.x, 24)
        XCTAssertEqual(o.y, f.midY - size.height / 2)
    }
}
