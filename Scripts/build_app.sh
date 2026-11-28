#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/AppleMusicRPC.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
BUILD_ARCH="${BUILD_ARCH:-universal}"

cd "$ROOT_DIR"

if [[ "$BUILD_ARCH" == "universal" ]]; then
    echo "🔨 Building AppleMusicRPC (universal: arm64 + x86_64)..."
    swift build -c release --disable-sandbox --arch arm64
    swift build -c release --disable-sandbox --arch x86_64

    ARM_BIN="$(swift build -c release --disable-sandbox --arch arm64 --show-bin-path)/AppleMusicRPC"
    X86_BIN="$(swift build -c release --disable-sandbox --arch x86_64 --show-bin-path)/AppleMusicRPC"

    if [[ ! -x "$ARM_BIN" || ! -x "$X86_BIN" ]]; then
        echo "Error: compiled binaries not found ($ARM_BIN / $X86_BIN)" >&2
        exit 1
    fi

    rm -rf "$APP_BUNDLE"
    mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
    lipo -create "$ARM_BIN" "$X86_BIN" -output "$MACOS_DIR/AppleMusicRPC"
else
    echo "🔨 Building AppleMusicRPC ($BUILD_ARCH)..."
    swift build -c release --disable-sandbox --arch "$BUILD_ARCH"
    BIN_PATH="$(swift build -c release --disable-sandbox --arch "$BUILD_ARCH" --show-bin-path)/AppleMusicRPC"

    if [[ ! -x "$BIN_PATH" ]]; then
        echo "Error: compiled binary not found at $BIN_PATH" >&2
        exit 1
    fi

    rm -rf "$APP_BUNDLE"
    mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
    cp "$BIN_PATH" "$MACOS_DIR/AppleMusicRPC"
fi

chmod +x "$MACOS_DIR/AppleMusicRPC"

echo "🎨 Generating AppIcon.icns..."
swift "$ROOT_DIR/Scripts/generate_icon.swift" "$RESOURCES_DIR/AppIcon.icns"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp -R "$ROOT_DIR/Resources/Localizations/"*.lproj "$RESOURCES_DIR/"
printf "APPL????" > "$CONTENTS_DIR/PkgInfo"

echo "🔏 Code-signing AppleMusicRPC.app (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "✅ Built app bundle: $APP_BUNDLE"
file "$MACOS_DIR/AppleMusicRPC"
