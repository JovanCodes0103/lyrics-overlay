<p align="center">
  <img src="assets/logo.png" width="160" alt="Lyrics Overlay logo">
</p>

# Lyrics Overlay

Floating macOS menubar app that shows live, time-synced lyrics for the
currently playing Spotify track. Karaoke-like overlay that never blocks your
clicks, never steals focus, and follows you across spaces.

Zero dependencies. No API keys. No account. Pure Swift + AppKit/SwiftUI.

## Download

Grab **[LyricsOverlay.dmg](https://github.com/JovanCodes0103/lyrics-overlay/releases/latest/download/LyricsOverlay.dmg)**
from the latest release, open it, and drag **LyricsOverlay** into **Applications**.

The app is ad-hoc signed (not notarized), so macOS Gatekeeper blocks the first
launch. To open it: right-click the app → **Open** → **Open**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/LyricsOverlay.app
```

## Quick start (build from source)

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

## Moving the panel

- Enable **Drag Mode** in the menubar (this turns click-through off; with
  click-through on, macOS passes all mouse events through the panel).
- Drag the panel anywhere. While dragging near a screen edge or corner, a
  colored outline previews the snap target — [Rectangle](https://rectangleapp.com)-style:
  edges snap to top/bottom/left/right positions, corners to quarter positions.
  Release to snap. Works on whichever monitor the cursor is on.
- **Reset Position** returns the panel to its default corner.

## Menubar controls

| Menu     | Options                    |
|----------|----------------------------|
| Layout   | Karaoke Bar, Floating Pill, Full Panel |
| Theme    | Dark, Light, Vibrancy                  |
| Accent   | Violet, Rose, Cyan, Lime, Gold, White  |
| Font Size| Small (26), Medium (34), Large (44), Huge (56) |
| Opacity  | 60%, 80%, 100%                         |
| Shape    | Square, Rounded, Pill                  |
| Size     | Small (0.7×), Medium (1×), Large (1.35×), X-Large (1.8×) |
| Drag Mode | Toggle: drag the panel (click-through off) or pass clicks through |
| Reset Position | Clear a dragged position, return to the default corner |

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
swift test               # 34 unit tests
swift build -c release   # release binary only
bash scripts/make_app.sh # full .app bundle with codesign
bash scripts/make_dmg.sh # distributable disk image
```

**Requirements:** macOS 14+, Swift 6 toolchain (Xcode 16+), Spotify desktop app.

## Privacy

- No API keys, no tokens, no accounts, no telemetry, no analytics.
- The only network calls are lyrics lookups to `lrclib.net`, sending the
  artist and track name of the song currently playing.
- Spotify state is read locally via AppleScript; nothing is sent to Spotify.
- Settings stay on your machine in `~/Library/Application Support/LyricsOverlay/`.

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
  OverlayPanel.swift      NSPanel: floating, click-through, drag, edge snapping
  MenubarController.swift NSStatusItem + config menu
  AppDelegate.swift       Wiring
  main.swift              Entry point
Tests/LyricsOverlayTests/ 34 XCTest tests
assets/                   Logo (SVG + PNG)
scripts/
  Info.plist              Bundle metadata (LSUIElement etc.)
  make_app.sh             Build, bundle, ad-hoc codesign
  make_dmg.sh             Distributable disk image
```
