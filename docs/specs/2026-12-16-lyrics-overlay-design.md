# Lyrics Overlay: Design Spec

Date: 2026-12-16. Status: approved by user.

## Intent

Floating macOS overlay that shows live, time-synced lyrics for the currently
playing Spotify track, so the user can sing along while working. Overlay must
never block clicks or take focus. Layouts, theme, opacity, and position are
switchable from a menubar.

## Why

User wants to sing lyrics while doing other work. Window pinned on top, out of
the way, legible from a desk distance.

## Goals

- Current line highlighted in sync with Spotify playback position
- Brush-less carousel: require no work from the user after launch
- Overlay floats above all windows but passes clicks through by default
- Three layouts: karaoke bar (bottom), floating pill (corner), full panel (center)
- Configurable theme, accent color, font size, opacity per layout
- Runs forever from a menubar item, no Dock icon

## Non-goals / anti-goals

- No Spotify API login: read state via AppleScript, no auth flow
- No lyrics search UI: lookup is automatic by track/artist
- No editing or manual lyric sync
- Not a general karaoke editor
- Overlay must not steal keyboard focus ever

## Constraints

- Host: arm64 macOS 27.3, Xcode 27.3, Swift 6.4. No third-party deps allowed
  (keep download-to-lag zero; everything ships as one built .app).
- Lyrics source: LRCLIB HTTP API, free, no key. Coverage not 100%: fallback
  shows unsynced lyrics when present, else track info only.
- First launch triggers macOS Automation permission prompt (app -> Spotify).
  One-time user click.

## Approaches considered

1. **SwiftUI overlay app (chosen):** NSWindow/NSPanel level `.floating`,
   `ignoresMouseEvents`, `collectionBehavior [.canJoinAllSpaces, .stationary]`.
   Real vibrancy materials, no dock icon, zero deps, small binary. Spotify read
   once per 500ms via NSAppleScript.
2. **Electron:** ~200MB install, npm dependency, worse window flattening and
   click-through, vibrancy is CSS faked. Rejected: heavy for a widget.
3. **Python:** no GUI toolkit installed; PyQt/PySide wheels for Python 3.14
   uncertain. Rejected.

## Architecture (decided)

One Swift package (SwiftPM, executable) producing an .app bundle.

- `SpotifyTrackMonitor`: on a 500ms Timer, NSAppleScript query returns
  `{name, artist, position, duration, playing?}`. Diffing detects track changes
  and pause/resume.
- `LyricProvider`: on track change, calls LRCLIB `/api/get?artist_name&track_name`
  (URL-encoded). Parses LRC. On 404, tries `/api/search` then falls back to
  plain text lyrics or empty.
- `OverlayPanel`: NSPanel. Content is `LyricOverlayView` (SwiftUI inside).
- `LyricOverlayView`: layout switch via enum `OverlayLayout`; renders prev /
  current / next lines from `LyricLine` array; current line scaled via
  `effect: .easeIn, value: position`, synced to playlist time.
- `AppConfig` + `ConfigStore`: JSON at
  `~/Library/Application Support/LyricsOverlay/config.json`.
- `MenubarController`: NSStatusItem with menu: layout pick, theme pick, accent
  color pick, font size slider, opacity slider, click-through toggle, Quit.
- App is `LSUIElement` (no Dock icon), `activate()` suppressed on panel, panel
  `ignoresMouseEvents = true` default.

## Edge cases (decided)

- Pause: freeze highlight at last position; dim content on resume unaffected.
- Track change: clear lyrics, show "loading", background URLSession fetch has a
  6s timeout; stale-response guard by (track, artist) token.
- LRCLIB miss: fallback text lyrics; if none, show track/artist only.
- Multi-display: panel follows screen where the mouse `NSScreen.main` reports
  at launch; position re-applied on screen changes (KVO on `NSScreen.screens`).

## Builder notes

- All times are seconds, Double. LRC parsing: `[mm:ss.xx]` regex.
- Tests: LRC parser unit tests + AppleScript string builder test. Manual
  checklist for overlay (click-through, focus, sync, layout switch).
- No git repo here yet: `git init` inside `lyrics-overlay/` only if an
  implementer wants it; user said no push anyway.

## Left to builder

- Exact default color palette and gradient (must stay within macOS vibrancy
  tokens plus one accent).
- Menubar UI wording.
- Where the current line sits vertically inside each panel.