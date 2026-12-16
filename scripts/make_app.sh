#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> Building release binary"
swift build -c release

APP=build/LyricsOverlay.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp .build/release/LyricsOverlay "$APP/Contents/MacOS/"
cp scripts/Info.plist "$APP/Contents/"

echo "==> Ad-hoc codesigning"
codesign --force --deep --sign - "$APP"

echo "==> Built $APP"
echo "    Run: open $APP"