# Lyrics Overlay

Floating macOS menubar app that shows live, time-synced lyrics for the
currently playing Spotify track. Karaoke-like overlay that never blocks your
clicks, never steals focus, and follows you across spaces.

## Quick start

```bash
bash scripts/make_app.sh
open build/LyricsOverlay.app
```

First launch: the system asks for Automation permission (app **LyricsOverlay**
wants to control **Spotify**). Click OK. This is a one-time prompt.

Quit from the menubar icon: ♫ → Quit LyricsOverlay.

## How it works

- **Lyrics source:** [LRCLIB](https://lrclib.net) — free, no API key needed.
  Coverage is not 100%; if synced lyrics are absent, the app falls back to
  plain lyrics or track info.
- **Spotify:** reads the current track and playback position via AppleScript.
  No login, no Spotify API key. Works with Spotify Free and Premium as long
  as the Spotify desktop app is running.
- **Sync:** every 500ms, the app reads the player position and highlights the
  matching lyric line. Line-level progress animates smoothly.

## Menubar controls

| Menu     | Options                    |
|----------|----------------------------|
| Layout   | Karaoke Bar, Floating Pill, Full Panel |
| Theme    | Dark, Light, Vibrancy                  |
| Accent   | Violet, Rose, Cyan, Lime, Gold, White  |
| Font Size| Small (26), Medium (34), Large (44), Huge (56) |
| Opacity  | 60%, 80%, 100%                         |
| Click-through | Toggle: pass clicks through or allow dragging |

All settings persist to
`~/Library/Application Support/LyricsOverlay/config.json`.

## Layouts

- **Karaoke Bar:** wide bottom strip, current line large with glow, next line
  dimmed above. Best for desktop singing.
- **Floating Pill:** compact corner pill. Track/artist header, then current
  lyric line. Least intrusive.
- **Full Panel:** centered card. Shows previous, current, and next lines plus
  a progress bar. Best for reading ahead.

## Build & test

```bash
swift test               # 29 unit tests
swift build -c release   # release binary only
bash scripts/make_app.sh # full .app bundle with codesign
```

**Requirements:** macOS 27+ (or 14+), Xcode 27, Spotify desktop app.

## Project layout

```
Sources/LyricsOverlay/
  Models.swift            LyricLine, TrackSnapshot, LyricsResult
  LRCParser.swift         LRC [mm:ss.xx] parser
  LyricsFetching.swift    LyricTransport + LyricsFetching protocols
  LRCLIBFetcher.swift     LRCLIB API client
  SpotifyScript.swift     AppleScript source + output parser
  SpotifyMonitor.swift    Timer-based NSAppleScript runner
  LyricsStore.swift       Orchestration: tick → fetch → sync
  AppConfig.swift         Codable config model
  ConfigStore.swift       JSON persistence
  Theme.swift             Accent color + background materials
  Layouts.swift           3 layout views
  LyricOverlayView.swift  Layout switch
  OverlayPanel.swift      NSPanel subclass (floating, transparent, click-through)
  MenubarController.swift NSStatusItem + config menu
  AppDelegate.swift       Wiring
  main.swift              Entry point
Tests/LyricsOverlayTests/ 29 XCTest tests
scripts/
  Info.plist              Bundle metadata (LSUIElement etc.)
  make_app.sh             Build, bundle, ad-hoc codesign
```