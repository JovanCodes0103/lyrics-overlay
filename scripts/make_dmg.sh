#!/bin/bash
# Build a distributable disk image: app + Applications shortcut for drag-install.
set -euo pipefail
cd "$(dirname "$0")/.."

bash scripts/make_app.sh

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -R build/LyricsOverlay.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "Lyrics Overlay" -srcfolder "$STAGE" -ov -format UDZO build/LyricsOverlay.dmg
echo "==> Built build/LyricsOverlay.dmg"
