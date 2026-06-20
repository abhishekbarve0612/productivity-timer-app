#!/usr/bin/env bash
#
# Build the macOS Tempo app (Release) and install it to /Applications.
# Run from anywhere: `apple/build-and-install.sh`
#
# Re-run this after editing code to refresh /Applications/Tempo.app.
set -euo pipefail

# Resolve the directory this script lives in, so paths work from any CWD.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT="$SCRIPT_DIR/Tempo.xcodeproj"
SCHEME="TempoMac"
TEAM="95GMV93KV2"                       # Apple Team ID (abhishek_barve@icloud.com)
DERIVED="$SCRIPT_DIR/.build"            # local, gitignored build dir
DEST="/Applications/Tempo.app"

echo "> Building ${SCHEME} (Release)..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED" \
  DEVELOPMENT_TEAM="$TEAM" \
  CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates \
  build

SRC="$DERIVED/Build/Products/Release/TempoMac.app"
if [[ ! -d "$SRC" ]]; then
  echo "✗ Build product not found at $SRC" >&2
  exit 1
fi

echo "> Installing to ${DEST} ..."
# Quit a running copy so the bundle isn't busy, then replace it.
killall TempoMac 2>/dev/null || true
rm -rf "$DEST"
cp -R "$SRC" "$DEST"

echo "> Verifying signature..."
codesign --verify --strict "$DEST" && echo "  signature OK"

echo "Installed. Launch from Spotlight/Launchpad ('Tempo') or:"
echo "    open \"$DEST\""
