#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/AppleMusicRPC.app"
PLIST_PATH="$ROOT_DIR/Resources/Info.plist"

if [[ "${1:-}" != "--skip-app-build" ]]; then
    "$ROOT_DIR/Scripts/build_app.sh"
fi

if [[ ! -d "$APP_BUNDLE" ]]; then
    echo "Error: $APP_BUNDLE not found. Run Scripts/build_app.sh first." >&2
    exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST_PATH")"
DMG_NAME="AppleMusicRPC-${VERSION}.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/applemusicrpc-dmg.XXXXXX")"

cleanup() {
    rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

cp -R "$APP_BUNDLE" "$STAGING_DIR/AppleMusicRPC.app"
ln -s /Applications "$STAGING_DIR/Applications"

rm -f "$DMG_PATH"
echo "💿 Creating $DMG_NAME..."
hdiutil create \
    -volname "Apple Music RPC" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_PATH"

echo "✅ Built DMG: $DMG_PATH"
shasum -a 256 "$DMG_PATH"
