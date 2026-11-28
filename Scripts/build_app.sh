#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/AppleMusicRPC.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"

echo "🔨 Building AppleMusicRPC (release)..."
swift build -c release --disable-sandbox

BIN_DIR="$(swift build -c release --disable-sandbox --show-bin-path)"
BIN_PATH="$BIN_DIR/AppleMusicRPC"

if [[ ! -x "$BIN_PATH" ]]; then
    echo "Error: compiled binary not found at $BIN_PATH" >&2
    exit 1
fi

rm -rf "$DIST_DIR/AppIcon.iconset" "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "🎨 Generating AppIcon.icns..."
swift "$ROOT_DIR/Scripts/generate_icon.swift" "$RESOURCES_DIR/AppIcon.icns"

cp "$BIN_PATH" "$MACOS_DIR/AppleMusicRPC"
chmod +x "$MACOS_DIR/AppleMusicRPC"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp -R "$ROOT_DIR/Resources/Localizations/"*.lproj "$RESOURCES_DIR/"
printf "APPL????" > "$CONTENTS_DIR/PkgInfo"

echo "🔏 Code-signing AppleMusicRPC.app (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "✅ Built app bundle: $APP_BUNDLE"
