#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIGURATION="${CONFIGURATION:-release}"
APP="build/Doppio.app"
LOCAL_KEYCHAIN="$HOME/Library/Keychains/doppio-signing.keychain-db"
KEYCHAIN_ARGS=()
if [[ -z "${SIGN_IDENTITY:-}" && -f "$LOCAL_KEYCHAIN" ]]; then
  security unlock-keychain -p "$(<"$HOME/.config/doppio-signing/keychain-password")" "$LOCAL_KEYCHAIN"
  SIGN_IDENTITY="$(security find-identity -p codesigning "$LOCAL_KEYCHAIN" | awk '/"Doppio Local Signing"/ { print $2; exit }')"
  KEYCHAIN_ARGS=(--keychain "$LOCAL_KEYCHAIN")
fi
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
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

sign() { codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} "$@"; }
sign --identifier dev.seiry.doppio.helper "$APP/Contents/MacOS/DoppioHelper"
sign "$APP"
codesign --verify --deep --strict "$APP"
codesign -dr - "$APP/Contents/MacOS/DoppioHelper" 2>&1 | grep designated

echo "Built $APP (signed with: $SIGN_IDENTITY)"
