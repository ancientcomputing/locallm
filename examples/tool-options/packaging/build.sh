#!/usr/bin/env bash
set -euo pipefail
# Builds dist/Tool Options.app, signed ad hoc for this Mac (APP_IDENTITY to sign with your own identity). An app bundle
# with usage descriptions is what lets macOS ask for Calendar, Reminders and Contacts access; `swift run` can't.
# Building MLX from source (for `--model mlx:…`) needs the Metal Toolchain: xcodebuild -downloadComponent MetalToolchain
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP="$ROOT/dist/Tool Options.app"
CONFIG="${CONFIG:-release}"
swift build --package-path "$ROOT" -c "$CONFIG"
BIN="$(swift build --package-path "$ROOT" -c "$CONFIG" --show-bin-path)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/ToolOptions" "$APP/Contents/MacOS/ToolOptions"
shopt -s nullglob
# The SDK's libraries next to the binary, and resource bundles (MLX's Metal shaders) in Resources.
for lib in "$BIN"/*.dylib; do cp "$lib" "$APP/Contents/MacOS/"; done
for fw in "$BIN"/*.framework; do cp -R "$fw" "$APP/Contents/MacOS/"; done
for bundle in "$BIN"/*.bundle; do cp -R "$bundle" "$APP/Contents/Resources/"; done
cp "$SCRIPT_DIR/Info.plist" "$APP/Contents/Info.plist"
codesign --force --deep --sign "${APP_IDENTITY:--}" "$APP"
echo "$APP"
