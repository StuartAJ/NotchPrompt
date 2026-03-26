#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="NotchPrompt"
BUILD_DIR="$ROOT_DIR/.build/release"
DIST_DIR="$ROOT_DIR/dist/$APP_NAME.app"
SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"

cd "$ROOT_DIR"
swift build -c release

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR/Contents/MacOS" "$DIST_DIR/Contents/Resources"

cp "$BUILD_DIR/$APP_NAME" "$DIST_DIR/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/App/Info.plist" "$DIST_DIR/Contents/Info.plist"

codesign --force --deep --sign "$SIGNING_IDENTITY" "$DIST_DIR"

if [[ -n "${NOTARIZE_KEYCHAIN_PROFILE:-}" ]]; then
  xcrun notarytool submit "$DIST_DIR" --keychain-profile "$NOTARIZE_KEYCHAIN_PROFILE" --wait
  xcrun stapler staple "$DIST_DIR"
fi

echo "Built $DIST_DIR"
