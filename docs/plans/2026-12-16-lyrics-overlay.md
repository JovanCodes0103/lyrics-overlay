# Lyrics Overlay Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A native macOS menubar app that floats time-synced Spotify lyrics over the desktop in three switchable layouts, click-through by default.

**Architecture:** SwiftPM executable. AppKit shell (NSApplication, NSStatusItem, NSPanel) hosts SwiftUI overlay content. A 500ms Timer polls Spotify via NSAppleScript; on track change an async LRCLIB fetch loads synced lyrics; a store computes the current line and intra-line progress from player position. Config persists as JSON and is edited from the menubar.

**Tech Stack:** Swift 6.4, macOS 27.3 (arm64), SwiftPM, AppKit + SwiftUI, NSAppleScript, URLSession, XCTest. No third-party dependencies.

**Spec:** `docs/specs/2026-12-16-lyrics-overlay-design.md`

## Global Constraints

- Swift tools 6.0, platform floor `.macOS(.v14)`. Target arm64-apple-macosx27.
- Zero third-party packages. Only Apple frameworks.
- App is `LSUIElement` (accessory activation policy): no Dock icon, never steals focus.
- Overlay panel: `.borderless + .nonactivatingPanel`, `level = .floating`, `ignoresMouseEvents = config.clickThrough` (default true), `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`, clear background.
- Spotify read only via NSAppleScript; no Spotify API auth. Info.plist carries `NSAppleEventsUsageDescription`.
- Lyrics source: LRCLIB, no key. `https://lrclib.net/api/get?artist_name=&track_name=`, fallback `/api/search`.
- All times are `Double` seconds. LRC timestamps `[mm:ss.xx]`.
- Config file: `~/Library/Application Support/LyricsOverlay/config.json`.
- Tests use XCTest (`swift test`). Pure logic is unit-tested; window/UI behavior is manual-verified.

## Review Focus

1. **Spotify not running / no track (AppleScript -1700):** overlay shows an idle "waiting for Spotify" state, never crashes, never spams. Pinned by Task 3 test `parseStopIsNoTrack` and Task 4 test `noTrackClearsLyrics`.
2. **Automation permission denied (AppleScript -1743):** status flips to `.denied`, overlay shows a one-line hint to allow access in System Settings. Pinned by Task 3 test `parseErrorDenied` and Task 4 test `deniedSetsStatus`.
3. **LRCLIB 404 or network down:** provider returns `.notFound`; store keeps showing track/artist, no stale lyrics from a previous track. Pinned by Task 2 test `fetch404IsNotFound` and Task 4 test `notFoundKeepsTrackInfo`.
4. **Rapid track skipping:** an in-flight fetch for an old track must not overwrite the new track's lyrics. Pinned by Task 4 test `staleFetchIgnored`.
5. **Pause/resume:** highlight freezes at last position while paused and resumes at the correct line. Pinned by Task 4 test `pausedFreezesIndex`.

---

### Task 1: Package scaffold + models + LRC parser

**Files:**
- Create: `Package.swift`
- Create: `Sources/LyricsOverlay/Models.swift`
- Create: `Sources/LyricsOverlay/LRCParser.swift`
- Create: `Sources/LyricsOverlay/main.swift` (placeholder `print` so the target links; replaced in Task 6)
- Test: `Tests/LyricsOverlayTests/LRCParserTests.swift`

**Interfaces:**
- Produces:
  - `struct LyricLine: Equatable, Sendable { let time: Double; let text: String }`
  - `struct TrackSnapshot: Equatable, Sendable { let name: String; let artist: String; let position: Double; let duration: Double; let isPlaying: Bool }`
  - `enum LyricsResult: Equatable, Sendable { case synced([LyricLine]); case plain(String); case notFound }`
  - `enum LRCParser { static func parse(_ lrc: String) -> [LyricLine] }`

- [ ] **Step 1: Write the failing tests**

`Tests/LyricsOverlayTests/LRCParserTests.swift`:
```swift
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
```

- [ ] **Step 2: Run to verify failure**

Run: `swift test from the package root.`
Expected: build FAIL (`LRCParser` undefined).

- [ ] **Step 3: Implement**

`Package.swift`:
```swift
// swift-tools-version:6.0
import PackageDescription
let package = Package(
    name: "LyricsOverlay",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "LyricsOverlay", path: "Sources/LyricsOverlay"),
        .testTarget(name: "LyricsOverlayTests", dependencies: ["LyricsOverlay"], path: "Tests/LyricsOverlayTests"),
    ]
)
```

`Models.swift`: the three types from Interfaces, exact fields.

`LRCParser.swift`: `enum LRCParser` with `static func parse(_ lrc: String) -> [LyricLine]`. Algorithm: split input by newline; per line, scan all leading `[mm:ss.xx]` (also accept `[mm:ss]`) bracket groups via regex `\[(\d{1,2}):(\d{2})(?:\.(\d{1,2}))?\]`, collecting times; the remaining text after the last bracket is the lyric (trim whitespace); skip lines whose text is empty or that contain only metadata tags (no time bracket, or bracket key not numeric like `[ti:]`); emit one `LyricLine` per (time,text) pair; sort ascending by time. `shortcut: ignores [offset:] and [length:] tags; add if a track is consistently misaligned.`

`main.swift`: `print("LyricsOverlay placeholder")` (keeps executable target linkable until Task 6).

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test`
Expected: PASS, 5 tests.

- [ ] **Step 5: Commit**

```bash
git init -q 2>/dev/null; git add Package.swift Sources Tests
git commit -q -m "feat: scaffold package, models, LRC parser

```

---

### Task 2: LRCLIB lyrics provider

**Files:**
- Create: `Sources/LyricsOverlay/LyricsFetching.swift`
- Create: `Sources/LyricsOverlay/LRCLIBFetcher.swift`
- Test: `Tests/LyricsOverlayTests/LRCLIBFetcherTests.swift`

**Interfaces:**
- Consumes: `LyricsResult`, `LRCParser.parse` (Task 1).
- Produces:
  - `protocol LyricTransport: Sendable { func get(_ url: URL) async throws -> (data: Data, status: Int) }`
  - `struct URLSessionTransport: LyricTransport` (real `URLSession.shared.data(for:)`, 6s timeout)
  - `protocol LyricsFetching: Sendable { func fetch(artist: String, track: String) async -> LyricsResult }`
  - `struct LRCLIBFetcher: LyricsFetching { init(transport: any LyricTransport = URLSessionTransport()) }`

- [ ] **Step 1: Write the failing tests**

Use a `StubTransport` recording requested URLs and returning canned `(Data, Int)`:
```swift
final class StubTransport: LyricTransport, @unchecked Sendable {
    var responses: [(Data, Int)] = []
    private(set) var urls: [URL] = []
    func get(_ url: URL) async throws -> (Data, Int) {
        urls.append(url)
        return responses.removeFirst()
    }
}
```
Tests:
- `getReturnsSynced`: stub returns 200 + JSON `{"syncedLyrics":"[00:01.00]hi","plainLyrics":null}` → `fetch` returns `.synced([LyricLine(time:1.0,text:"hi")])`; first URL contains `/api/get`, `artist_name=` and `track_name=` percent-encoded.
- `get404FallsBackToSearch`: first response 404, second response 200 + JSON array `[{"syncedLyrics":"[00:02.00]yo","plainLyrics":null}]` → returns `.synced`; second URL contains `/api/search`; artist/track encoded.
- `searchMissReturnsPlain`: get 404, search 200 + `[{"syncedLyrics":null,"plainLyrics":"line1\nline2"}]` → `.plain("line1\nline2")`.
- `fetch404IsNotFound`: get 404, search 404 → `.notFound`.
- `transportThrowIsNotFound`: stub throws → `.notFound` (no crash).

- [ ] **Step 2: Run to verify failure**

Run: `swift test --filter LRCLIBFetcherTests`
Expected: FAIL (`LRCLIBFetcher` undefined).

- [ ] **Step 3: Implement**

`LyricsFetching.swift`: the two protocols + `URLSessionTransport` (configure `URLSessionConfiguration` with `timeoutIntervalForRequest = 6`).

`LRCLIBFetcher.swift`: `fetch` builds `/api/get?artist_name=<pct>&track_name=<pct>` (use `URLComponents` + `URLQueryItem`, which encodes). Decode `struct GetResponse: Decodable { let syncedLyrics: String?; let plainLyrics: String? }`. On 200 with `syncedLyrics` non-nil → `.synced(LRCParser.parse(...))`. On 404 or nil synced, call `/api/search` with same query; decode `[GetResponse]`; pick first with `syncedLyrics` → `.synced`; else first with `plainLyrics` → `.plain`; else `.notFound`. Wrap all in `do/catch`; any throw → `.notFound`. `shortcut: picks first search match; refine by duration match if wrong lyrics appear.`

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test --filter LRCLIBFetcherTests`
Expected: PASS, 5 tests.

- [ ] **Step 5: Commit**

```bash
git add Sources/LyricsOverlay/LyricsFetching.swift Sources/LyricsOverlay/LRCLIBFetcher.swift Tests
git commit -q -m "feat: LRCLIB lyrics provider with search fallback

```

---

### Task 3: Spotify AppleScript monitor (pure parse + script source)

**Files:**
- Create: `Sources/LyricsOverlay/SpotifyScript.swift`
- Create: `Sources/LyricsOverlay/SpotifyMonitor.swift`
- Test: `Tests/LyricsOverlayTests/SpotifyScriptTests.swift`

**Interfaces:**
- Consumes: `TrackSnapshot` (Task 1).
- Produces:
  - `enum SpotifyEvent: Equatable, Sendable { case track(TrackSnapshot); case noTrack; case error(String) }`
  - `enum SpotifyScript { static let separator: String; static func source() -> String; static func parse(_ output: String) -> SpotifyEvent }`
  - `@MainActor final class SpotifyMonitor: ObservableObject { init(interval: TimeInterval = 0.5, runner: @escaping @Sendable (String) -> SpotifyEvent = SpotifyMonitor.liveRunner); private(set) var event: SpotifyEvent; func start(); func stop() }`

- [ ] **Step 1: Write the failing tests**

```swift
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
```

- [ ] **Step 2: Run to verify failure**

Run: `swift test --filter SpotifyScriptTests`
Expected: FAIL (`SpotifyScript` undefined).

- [ ] **Step 3: Implement**

`SpotifyScript.swift`:
- `separator = "\u{1F}"` (unit separator, won't appear in track text).
- `source()`: returns AppleScript that wraps `player state` and `current track` reads in `try`; returns `"STOP"` when stopped or when reading current track errors; returns `"ERR" & separator & errMsg` on error; otherwise `name & sep & artist & sep & (position as string) & sep & (duration as string) & sep & state`.
- `parse(_ output:)`: if empty or `"STOP"` → `.noTrack`. If starts with `"ERR" + separator` → split; if remainder contains `-1743` or `Not authorized` → `.error("denied")`, else `.error(remainder)`. Else split by separator into 5 fields; parse `position`/`duration` via `Double(...)` (default 0 on failure); `isPlaying = (state == "playing")`; return `.track`. Any field-count mismatch → `.noTrack`.

`SpotifyMonitor.swift`: `@MainActor` class. Holds a `Timer?`. `start()` schedules a repeating timer at `interval` that calls `event = runner(SpotifyScript.source())` then `objectWillChange.send()`. `stop()` invalidates. `liveRunner` is a `@Sendable` closure that runs `NSAppleScript(source:)?.executeAndReturnError(nil)`, extracts `stringValue`, and returns `SpotifyScript.parse(...)`. If `NSAppleScript` init fails or execution returns no string, return `.error("script")`. `init` stores interval+runner; default runner = `liveRunner`. `event` starts `.noTrack`.

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test --filter SpotifyScriptTests`
Expected: PASS, 7 tests.

- [ ] **Step 5: Commit**

```bash
git add Sources/LyricsOverlay/SpotifyScript.swift Sources/LyricsOverlay/SpotifyMonitor.swift Tests
git commit -q -m "feat: Spotify AppleScript monitor and event parser

```

---

### Task 4: LyricsStore (combines monitor + fetcher, computes sync)

**Files:**
- Create: `Sources/LyricsOverlay/LyricsStore.swift`
- Test: `Tests/LyricsOverlayTests/LyricsStoreTests.swift`

**Interfaces:**
- Consumes: `SpotifyEvent`, `TrackSnapshot`, `LyricsResult`, `LyricLine`, `LyricsFetching` (Tasks 1-3).
- Produces:
  - `enum StoreStatus: Equatable { case idle, loading, ready, denied, noLyrics }`
  - `@MainActor final class LyricsStore: ObservableObject`:
    - `init(monitor: SpotifyMonitor, fetcher: any LyricsFetching)`
    - `@Published private(set) var track: TrackSnapshot?`
    - `@Published private(set) var lyrics: LyricsResult = .notFound`
    - `@Published private(set) var status: StoreStatus = .idle`
    - `func tick(_ event: SpotifyEvent)` (called by monitor each poll; also testable directly)
    - `var currentIndex: Int?` (index of line whose `time <= track.position < nextLine.time`; nil if before first or no synced lyrics)
    - `func progress(in line: LyricLine) -> Double` (0...1 fraction of the line elapsed; 0 if no next line / duration unknown)

- [ ] **Step 1: Write the failing tests**

Use fakes: `FakeFetcher: LyricsFetching` returning a scripted `LyricsResult` after an optional `Task.sleep`, recording the (artist,track) it was asked for; `SpotifyMonitor(interval:runner:)` with a runner the test drives, or call `store.tick(...)` directly.
- `tickTrackLoadsLyrics`: tick `.track(a)`; await fetch; `status == .ready`, `lyrics == .synced([...])`, `track == a`.
- `noTrackClearsLyrics`: tick `.track(a)`, await ready; tick `.noTrack`; `track == nil`, `lyrics == .notFound`, `status == .idle`.
- `deniedSetsStatus`: tick `.error("denied")`; `status == .denied`, `track == nil`.
- `notFoundKeepsTrackInfo`: fetcher returns `.notFound`; tick `.track(a)`; `track == a`, `status == .noLyrics`, `lyrics == .notFound`.
- `staleFetchIgnored`: fetcher delays 50ms for track A, returns instantly for track B; tick `.track(A)`, tick `.track(B)`; await; final `lyrics` belong to B, not A. (Token guard: store keeps a `currentToken: UUID` set on each track change; the async continuation captures it and discards results whose token != current.)
- `currentIndexMidSong`: synced lines at times [0,10,20]; `track.position = 12` → `currentIndex == 1`.
- `currentIndexBeforeFirst`: position 0 with first line at 5 → `currentIndex == nil`.
- `progressWithinLine`: line.time 10, next line.time 20, position 12 → `progress == 0.2` (±0.001).
- `pausedFreezesIndex`: tick `.track(playing:false, position:12)` with lines [0,10,20]; `currentIndex == 1`; ticking the same paused snapshot again does not advance.

- [ ] **Step 2: Run to verify failure**

Run: `swift test --filter LyricsStoreTests`
Expected: FAIL (`LyricsStore` undefined).

- [ ] **Step 3: Implement**

`LyricsStore.swift`:
- `private var currentToken = UUID()`.
- `tick(_ event:)`: switch event.
  - `.track(t)`: set `track = t`. If `(t.name, t.artist)` differs from the last fetched key: bump `currentToken = UUID()`, set `status = .loading`, `lyrics = .notFound`, capture `let token = currentToken`, launch `Task { let result = await fetcher.fetch(artist: t.artist, track: t.name); await MainActor.run { guard token == self.currentToken else { return }; self.lyrics = result; self.status = result == .notFound ? .noLyrics : .ready } }`. Else (same track): just update position (no refetch).
  - `.noTrack`: `currentToken = UUID()` (invalidate in-flight), `track = nil`, `lyrics = .notFound`, `status = .idle`.
  - `.error(let m)`: `currentToken = UUID()`, `track = nil`, `lyrics = .notFound`, `status = m == "denied" ? .denied : .idle`.
- `currentIndex`: guard `case .synced(let lines) = lyrics`, let `pos = track?.position` else return nil; return last index `i` where `lines[i].time <= pos`; nil if none.
- `progress(in line:)`: guard `case .synced(let lines) = lyrics`, let `pos = track?.position`, let `i = lines.firstIndex(of: line)` else return 0; `let start = line.time`; `let end = i+1 < lines.count ? lines[i+1].time : (track?.duration ?? start + 1)`; `guard end > start else { return 0 }`; return `min(max((pos - start)/(end - start), 0), 1)`.
- The monitor wiring (calling `tick` on each poll) happens in Task 6's AppDelegate via `monitor.$event` observation or a direct callback; the store itself is driven by `tick` so it stays testable.

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test --filter LyricsStoreTests`
Expected: PASS, 9 tests.

- [ ] **Step 5: Commit**

```bash
git add Sources/LyricsOverlay/LyricsStore.swift Tests
git commit -q -m "feat: lyrics store with sync, stale-fetch guard, pause handling

```

---

### Task 5: AppConfig + ConfigStore

**Files:**
- Create: `Sources/LyricsOverlay/AppConfig.swift`
- Create: `Sources/LyricsOverlay/ConfigStore.swift`
- Test: `Tests/LyricsOverlayTests/ConfigStoreTests.swift`

**Interfaces:**
- Produces:
  - `struct AppConfig: Codable, Equatable` with nested `enum Layout: String, Codable, CaseIterable { case karaokeBar, floatingPill, fullPanel }`, `enum Theme: String, Codable, CaseIterable { case dark, light, vibrancy }`, `enum Corner: String, Codable, CaseIterable { case topLeading, topTrailing, bottomLeading, bottomTrailing, bottomCenter, topCenter }`. Fields + defaults: `layout = .karaokeBar`, `theme = .dark`, `accentHex = "#7C5CFF"`, `fontSize = 34`, `opacity = 0.9`, `clickThrough = true`, `corner = .bottomCenter`.
  - `@MainActor final class ConfigStore: ObservableObject { @Published var config: AppConfig; init(url: URL? = nil); func save(); static func load(from url: URL) -> AppConfig }`
  - default URL: `~/Library/Application Support/LyricsOverlay/config.json`.

- [ ] **Step 1: Write the failing tests**

- `defaultsWhenNoFile`: `ConfigStore.load(from: tempMissingURL)` returns `AppConfig()` (all defaults).
- `roundTrip`: write a modified config via `store.save()` to a temp URL; `ConfigStore.load(from: sameURL)` equals it.
- `corruptFileFallsBackToDefaults`: write garbage bytes to URL; `load` returns defaults (no crash).

- [ ] **Step 2: Run to verify failure**

Run: `swift test --filter ConfigStoreTests`
Expected: FAIL (`AppConfig` undefined).

- [ ] **Step 3: Implement**

`AppConfig.swift`: struct + nested enums exactly as specified; `Codable` synthesized.

`ConfigStore.swift`: `init(url:)` defaults to the Application Support path (create directory with `.createDirectory` if needed). `load(from:)`: read `Data`; `JSONDecoder().decode(AppConfig.self, from:)`; on any error return `AppConfig()`. `config` published; `save()`: `JSONEncoder().encode(config)` (`.prettyPrinted`, `.sortedKeys`) written atomically to `url`. `ConfigStore` holds the `url` it loaded from so `save` writes back to it.

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test --filter ConfigStoreTests`
Expected: PASS, 3 tests.

- [ ] **Step 5: Commit**

```bash
git add Sources/LyricsOverlay/AppConfig.swift Sources/LyricsOverlay/ConfigStore.swift Tests
git commit -q -m "feat: app config model and JSON store

```

---

### Task 6: AppKit shell (AppDelegate, OverlayPanel, app entry, Info.plist)

**Files:**
- Create: `Sources/LyricsOverlay/OverlayPanel.swift`
- Create: `Sources/LyricsOverlay/AppDelegate.swift`
- Modify: `Sources/LyricsOverlay/main.swift` (replace placeholder with real entry)
- Create: `scripts/Info.plist`
- Create: `scripts/make_app.sh`

**Interfaces:**
- Consumes: `LyricsStore`, `SpotifyMonitor`, `ConfigStore`, `AppConfig` (Tasks 3-5); `LyricOverlayView` (Task 7, referenced by AppDelegate; Task 6 ships a temporary placeholder view so it compiles and runs, replaced in Task 7).
- Produces:
  - `final class OverlayPanel: NSPanel { init(config: AppConfig, store: LyricsStore); func apply(config: AppConfig) }`
  - `final class AppDelegate: NSObject, NSApplicationDelegate`
  - `scripts/make_app.sh` builds release, assembles `LyricsOverlay.app`, ad-hoc codesigns.

- [ ] **Step 1: Implement OverlayPanel**

`OverlayPanel.swift`: subclass `NSPanel`. `init(config:store:)`: `super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)`. Set `level = .floating`, `isOpaque = false`, `backgroundColor = .clear`, `hasShadow = false`, `isMovable = false`, `isMovableByWindowBackground = false`, `hidesOnDeactivate = false`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`, `ignoresMouseEvents = config.clickThrough`, `becomesKeyOnlyIfNeeded = true`. Content: `NSHostingView(rootView: LyricOverlayView(store: store, config: config))` (Task 7); for Task 6 use a placeholder `Text("LyricsOverlay")` view so it compiles. `apply(config:)`: update `ignoresMouseEvents = config.clickThrough`, re-set `contentView`'s hosting root with new config, and reposition.
- Positioning: compute panel size from layout (karaokeBar: width = 720, height = 130; floatingPill: 320x110; fullPanel: 560x360) and place per `config.corner` on `NSScreen.main?.visibleFrame` with a 24pt margin. `bottomCenter` → x centered, y = frame.minY + 24. `topCenter` → y = frame.maxY - height - 24. Corners → corresponding edge + margin.
- Reposition on screen change: observe `NSApplication.didChangeScreenParametersNotification` → reposition.

- [ ] **Step 2: Implement AppDelegate + entry**

`AppDelegate.swift`: holds `ConfigStore`, `SpotifyMonitor`, `LyricsStore`, `OverlayPanel`, `MenubarController` (Task 8; for Task 6 create a minimal status item with Quit only, replaced in Task 8). `applicationDidFinishLaunching`: `NSApp.setActivationPolicy(.accessory)`; build monitor + fetcher + store; wire monitor to store: observe `monitor.$event` (Combine `sink`) and call `store.tick(event)` on each change; `monitor.start()`; create panel with current config + store; `panel.orderFrontRegardless()`. Observe `configStore.$config` (Combine `sink`) → `panel.apply(config:)`. Create status item.
`main.swift`: replace placeholder with:
```swift
import AppKit
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
```

- [ ] **Step 3: Info.plist + make_app.sh**

`scripts/Info.plist`: keys `CFBundleName=LyricsOverlay`, `CFBundleIdentifier=local.lyrics.overlay`, `CFBundleExecutable=LyricsOverlay`, `CFBundlePackageType=APPL`, `LSUIElement=true`, `NSAppleEventsUsageDescription=LyricsOverlay reads the current Spotify track to show synced lyrics.`, `LSMinimumSystemVersion=14.0`.
`scripts/make_app.sh`:
```bash
#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP=build/LyricsOverlay.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/LyricsOverlay "$APP/Contents/MacOS/"
cp scripts/Info.plist "$APP/Contents/"
codesign --force --deep --sign - "$APP"
echo "built $APP"
```
Make executable: `chmod +x scripts/make_app.sh`.

- [ ] **Step 4: Build the .app and verify it launches**

Run: `bash scripts/make_app.sh && open build/LyricsOverlay.app`
Expected: app builds; a small floating "LyricsOverlay" text panel appears at bottom-center; menubar shows an icon with Quit. No Dock icon. Clicking through the panel reaches windows behind it. Quit from menubar works.
(If Automation prompt appears, click OK; if denied, re-run after enabling in System Settings > Privacy & Security > Automation.)

- [ ] **Step 5: Commit**

```bash
git add Sources/LyricsOverlay/OverlayPanel.swift Sources/LyricsOverlay/AppDelegate.swift Sources/LyricsOverlay/main.swift scripts
git commit -q -m "feat: AppKit shell, floating click-through panel, app bundle

```

---

### Task 7: LyricOverlayView + three layouts + theme

**Files:**
- Create: `Sources/LyricsOverlay/LyricOverlayView.swift`
- Create: `Sources/LyricsOverlay/Layouts.swift`
- Create: `Sources/LyricsOverlay/Theme.swift`
- Modify: `Sources/LyricsOverlay/OverlayPanel.swift` (use real `LyricOverlayView` instead of placeholder)

**Interfaces:**
- Consumes: `LyricsStore` (`track`, `lyrics`, `status`, `currentIndex`, `progress(in:)`), `AppConfig` (`layout`, `theme`, `accentHex`, `fontSize`, `opacity`).
- Produces:
  - `struct LyricOverlayView: View { let store: LyricsStore; let config: AppConfig }`
  - `struct KaraokeBarView: View`, `struct FloatingPillView: View`, `struct FullPanelView: View` (each takes store+config)
  - `enum Theme { static func background(_ theme: AppConfig.Theme) -> some View; static func accent(_ hex: String) -> Color }`

- [ ] **Step 1: Implement Theme**

`Theme.swift`: `accent(_ hex:)` parses `#RRGGBB` to `Color` (fallback `.purple` on bad hex). `background(_:)`: `.dark` → `Color.black.opacity(0.55)`; `.light` → `Color.white.opacity(0.6)`; `.vibrancy` → `.ultraThinMaterial`. Returns `some View` via `@ViewBuilder`.

- [ ] **Step 2: Implement layout views**

`Layouts.swift`. Shared helper to get current/next/prev line text from store:
- `currentLineText`: `lyrics` synced + `currentIndex` → that line's text; else if `.plain` → first 2 lines joined; else if `status == .denied` → "Allow Spotify access in System Settings"; else if `status == .noLyrics` → "No synced lyrics found"; else if `track != nil` → "Loading…"; else → "Waiting for Spotify".
- `nextLineText`: synced + currentIndex+1 → that text; else "".
- `prevLineText`: synced + currentIndex-1 → that text; else "".

`KaraokeBarView`: HStack-free vertical: next line (small, dim, top), current line (large `config.fontSize`, accent glow via `.shadow(color: accent, radius: 8)`), thin progress bar under current line width = `store.progress(in: currentLine)`. Background = `Theme.background`, corner radius 18, padding. Frame ~720x130.
`FloatingPillView`: compact rounded pill: small track/artist header, current line medium, next line tiny dim. Frame ~320x110, corner radius 22.
`FullPanelView`: centered translucent card: track/artist header, prev line dim, current line big accent, next line dim, progress bar, frame ~560x360, corner radius 24.
All three: `.opacity(config.opacity)`, font sizes scale from `config.fontSize`, accent color from `Theme.accent(config.accentHex)`.

- [ ] **Step 3: Implement LyricOverlayView switch + wire into panel**

`LyricOverlayView.swift`:
```swift
struct LyricOverlayView: View {
    @ObservedObject var store: LyricsStore
    let config: AppConfig
    var body: some View {
        Group {
            switch config.layout {
            case .karaokeBar: KaraokeBarView(store: store, config: config)
            case .floatingPill: FloatingPillView(store: store, config: config)
            case .fullPanel: FullPanelView(store: store, config: config)
            }
        }
    }
}
```
`OverlayPanel.swift`: replace the placeholder `Text("LyricsOverlay")` hosting root with `LyricOverlayView(store: store, config: config)`. In `apply(config:)`, rebuild the hosting view root with the new config so layout switches take effect, then reposition.

- [ ] **Step 4: Build and visually verify all three layouts**

Run: `bash scripts/make_app.sh && open build/LyricsOverlay.app`
With Spotify playing: switch layout via the (Task 8) menubar; until Task 8, temporarily edit `AppConfig` default `layout` and rebuild to see each. Verify: current line highlighted in sync, progress bar advances, next/prev lines dim, theme/accent/opacity apply, panel floats above other windows and clicks pass through. Take a screenshot of each layout for the record.

- [ ] **Step 5: Commit**

```bash
git add Sources/LyricsOverlay/LyricOverlayView.swift Sources/LyricsOverlay/Layouts.swift Sources/LyricsOverlay/Theme.swift Sources/LyricsOverlay/OverlayPanel.swift
git commit -q -m "feat: three overlay layouts with theme and live sync

```

---

### Task 8: Menubar config menu

**Files:**
- Create: `Sources/LyricsOverlay/MenubarController.swift`
- Modify: `Sources/LyricsOverlay/AppDelegate.swift` (use real MenubarController)

**Interfaces:**
- Consumes: `ConfigStore` (`config`, `save`), `OverlayPanel`, `LyricsStore`.
- Produces:
  - `final class MenubarController { init(configStore: ConfigStore, panel: OverlayPanel, store: LyricsStore) }` builds the `NSStatusItem` menu.

- [ ] **Step 1: Implement MenubarController**

`MenubarController.swift`: create `NSStatusItem` with `button.image = NSImage(systemSymbolName: "music.note", accessibilityDescription: "Lyrics")`. Build `NSMenu`:
- Header (disabled): current track/artist from `store.track` (refresh on `store.objectWillChange` via Combine sink rebuilding the header item).
- Separator.
- "Layout" submenu: three items (Karaoke Bar / Floating Pill / Full Panel), checkmark on current; click sets `configStore.config.layout`, `configStore.save()`.
- "Theme" submenu: Dark / Light / Vibrancy, checkmark; sets `theme`, saves.
- "Accent" submenu: a few preset hex swatches (`#7C5CFF`, `#FF5C8A`, `#5CD6FF`, `#7CFF6B`, `#FFD25C`), checkmark; sets `accentHex`, saves.
- "Font Size" submenu: Small/Medium/Large/ Huge mapping to 26/34/44/56; sets `fontSize`, saves.
- "Opacity" submenu: 60/80/100% → 0.6/0.8/1.0; sets `opacity`, saves.
- Toggle item "Click-through" with checkmark = `config.clickThrough`; toggles, saves.
- Separator. "Quit LyricsOverlay" → `NSApp.terminate(nil)`.
Each config mutation triggers `panel.apply(config:)` via the AppDelegate's `configStore.$config` sink (already wired in Task 6), so no extra plumbing here.

- [ ] **Step 2: Wire into AppDelegate**

`AppDelegate.swift`: replace the minimal status item from Task 6 with `MenubarController(configStore:panel:store:)`; keep a strong reference.

- [ ] **Step 3: Build and verify menu drives overlay live**

Run: `bash scripts/make_app.sh && open build/LyricsOverlay.app`
Verify: changing layout/theme/accent/font/opacity/click-through from the menubar updates the floating overlay immediately and persists across relaunch (quit, reopen, settings retained). Header shows the playing track.

- [ ] **Step 4: Commit**

```bash
git add Sources/LyricsOverlay/MenubarController.swift Sources/LyricsOverlay/AppDelegate.swift
git commit -q -m "feat: menubar config menu for layout, theme, accent, opacity, click-through

```

---

### Task 9: Final integration, manual verification, README

**Files:**
- Create: `README.md`
- (verify-only for all other files)

**Interfaces:** none new.

- [ ] **Step 1: Full test suite green**

Run: `swift test`
Expected: PASS, all tasks' tests (LRCParser 5, LRCLIBFetcher 5, SpotifyScript 7, LyricsStore 9, ConfigStore 3 = 29).

- [ ] **Step 2: Build .app and run the manual checklist**

Run: `bash scripts/make_app.sh && open build/LyricsOverlay.app`
Checklist (Spotify playing a track with synced lyrics on LRCLIB):
- Overlay appears at chosen corner/edge, floats above other apps.
- Current line highlights in sync with playback; progress bar advances.
- Click-through: clicks pass through the overlay to windows behind.
- No focus steal: typing in another app is uninterrupted when overlay updates.
- Pause: highlight freezes; resume continues at correct line.
- Skip track: lyrics reload for the new track within ~1s.
- Switch layout/theme/accent/font/opacity from menubar: overlay updates live.
- Quit + relaunch: settings persist.
- Stop Spotify: overlay shows "Waiting for Spotify".
- Kill network: overlay shows track info / "No synced lyrics found", no crash.
- Screenshot each of the three layouts for the record.

- [ ] **Step 3: Write README**

`README.md`: what it is, how to build (`bash scripts/make_app.sh`), how to run (`open build/LyricsOverlay.app`), the one-time Automation permission step, how to configure from the menubar, the three layouts, lyrics source + coverage note, how to run tests (`swift test`).

- [ ] **Step 4: Commit**

```bash
git add README.md
git commit -q -m "docs: README + final integration verification

```

---

## Self-Review

**Spec coverage:** intent/goals → Tasks 1-9. Non-goals (no Spotify auth, no lyrics search UI) → honored: AppleScript-only monitor (Task 3), automatic LRCLIB lookup (Task 2). Constraints (LSUIElement, click-through, LRCLIB, config path) → Tasks 5,6,8. Three layouts → Task 7. Edge cases (pause, track change, LRCLIB miss, multi-display) → Tasks 3,4,6. Approaches chosen → Task 6 architecture. Builder notes (times Double, LRC regex, tests) → Tasks 1,4,9.

**Step scan:** every step names one action with a checkable result (test file/assertions, exact signature, build/run command + expected output, commit). No "TBD"/"handle edge cases" lines. Algorithmic bodies given only where signature+tests don't determine them (LRCParser scan, progress math, positioning, parse rules).

**Type consistency:** `LyricLine`, `TrackSnapshot`, `LyricsResult`, `SpotifyEvent`, `StoreStatus`, `AppConfig`/`Layout`/`Theme`/`Corner`, `LyricsStore.currentIndex`/`progress(in:)`, `OverlayPanel.apply(config:)`, `ConfigStore.save()/load(from:)` — names match across consuming tasks (4,6,7,8). `LyricOverlayView(store:config:)` consistent in Tasks 6 and 7.

**Review Focus:** all five failure modes pinned to tests in owning tasks (Spotify absent → Task 3/4; denied → Task 3/4; LRCLIB 404 → Task 2/4; stale fetch → Task 4; pause → Task 4). Multi-display + focus-steal + click-through are manual-checked in Task 9 (window behavior not unit-testable).

**Proportion:** plan is ~2x spec length; code blocks are signatures/tests/commands, not full bodies. Acceptable for a from-scratch native app with 9 testable deliverables.