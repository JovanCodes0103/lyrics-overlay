import XCTest
@testable import LyricsOverlay

final class ConfigStoreTests: XCTestCase {
    @MainActor
    func testDefaultsWhenNoFile() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("lyrics-overlay-test-\(UUID().uuidString).json")
        try? FileManager.default.removeItem(at: url)
        let loaded = ConfigStore.load(from: url)
        XCTAssertEqual(loaded, AppConfig())
    }
    @MainActor
    func testRoundTrip() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("lyrics-overlay-test-\(UUID().uuidString).json")
        try? FileManager.default.removeItem(at: url)
        let store = ConfigStore(url: url)
        var cfg = store.config
        cfg.layout = .floatingPill
        cfg.theme = .light
        cfg.accentHex = "#FF5C8A"
        cfg.fontSize = 44
        cfg.opacity = 0.8
        cfg.clickThrough = false
        cfg.corner = .topTrailing
        store.config = cfg
        store.save()
        let reloaded = ConfigStore.load(from: url)
        XCTAssertEqual(reloaded, cfg)
        try? FileManager.default.removeItem(at: url)
    }
    @MainActor
    func testCorruptFileFallsBackToDefaults() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("lyrics-overlay-test-\(UUID().uuidString).json")
        try? "not json".data(using: .utf8)?.write(to: url)
        let loaded = ConfigStore.load(from: url)
        XCTAssertEqual(loaded, AppConfig())
        try? FileManager.default.removeItem(at: url)
    }
}