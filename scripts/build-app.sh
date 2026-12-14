#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIGURATION="${CONFIGURATION:-release}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
APP="build/Doppio.app"
ARCHS=(--arch arm64 --arch x86_64)

swift build -c "$CONFIGURATION" "${ARCHS[@]}"
BIN_DIR="$(swift build -c "$CONFIGURATION" "${ARCHS[@]}" --show-bin-path)"

/bin/rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Library/LaunchDaemons"
cp "$BIN_DIR/Doppio" "$BIN_DIR/DoppioHelper" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/dev.seiry.doppio.helper.plist "$APP/Contents/Library/LaunchDaemons/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp -R Resources/*.lproj "$APP/Contents/Resources/"

sign() { codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$@"; }
sign --identifier dev.seiry.doppio.helper "$APP/Contents/MacOS/DoppioHelper"
sign "$APP"
codesign --verify --deep --strict "$APP"

echo "Built $APP (signed with: $SIGN_IDENTITY)"
