#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIGURATION="${CONFIGURATION:-release}"
APP="build/IceTea, Man!.app"
VERSION="${VERSION:-$(TZ=Asia/Shanghai date +%Y.%m%d.%H%M)}"
if [[ -z "${SIGN_IDENTITY:-}" ]]; then
  SIGN_IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/"(Apple Development|Developer ID Application): / { print $2; exit }')"
fi
if [[ -z "$SIGN_IDENTITY" ]]; then
  echo "warning: no Apple Development identity; ad-hoc signing makes launchd pin the helper by cdhash" >&2
  SIGN_IDENTITY="-"
fi
ARCHS=(--arch arm64 --arch x86_64)

swift build -c "$CONFIGURATION" "${ARCHS[@]}"
BIN_DIR="$(swift build -c "$CONFIGURATION" "${ARCHS[@]}" --show-bin-path)"

/bin/rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Library/LaunchDaemons"
cp "$BIN_DIR/IceTeaMan" "$BIN_DIR/IceTeaManHelper" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" -c "Set :CFBundleVersion $VERSION" "$APP/Contents/Info.plist"
cp Resources/dev.seiry.iceteaman.helper.plist "$APP/Contents/Library/LaunchDaemons/"
cp Resources/AppIcon.icns Resources/AppIconEmpty.icns Resources/MenuBar/*.png "$APP/Contents/Resources/"
cp -R Resources/*.lproj "$APP/Contents/Resources/"

sign() { codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$@"; }
sign --identifier dev.seiry.iceteaman.helper "$APP/Contents/MacOS/IceTeaManHelper"
sign "$APP"
codesign --verify --deep --strict "$APP"
codesign -dr - "$APP/Contents/MacOS/IceTeaManHelper" 2>&1 | grep designated

echo "Built $APP $VERSION (signed with: $SIGN_IDENTITY)"
