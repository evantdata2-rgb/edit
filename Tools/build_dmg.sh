#!/bin/bash
# Developer/test DMG only; never substitute a standalone app if the real extension cannot be built.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname -s)" = Darwin ] || { echo "macOS required."; exit 1; }
SDK_ROOT="$(bash Tools/find_sdk.sh)" || { echo "Apple Workflow Extension SDK not installed."; exit 78; }
# Use the exact installed SDK layout and template settings.
export HIJLAN_SDK_ROOT="$SDK_ROOT"
OUT="$PWD/build-ci"
mkdir -p "$OUT"
xcodebuild -project "HIJLAN Studio.xcodeproj" -scheme "HIJLAN Studio" -configuration Release -destination "generic/platform=macOS" -derivedDataPath "$OUT/Derived" CODE_SIGNING_ALLOWED=NO HIJLAN_SDK_ROOT="$SDK_ROOT" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
APP="$OUT/Derived/Build/Products/Release/HIJLAN Studio.app"
APPEX="$APP/Contents/PlugIns/HIJLAN Studio Extension.appex"
test -d "$APPEX"
test -f "$APPEX/Contents/Info.plist"
APP_BIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
EXT_BIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APPEX/Contents/Info.plist")"
lipo "$APP/Contents/MacOS/$APP_BIN" -verify_arch arm64 x86_64
lipo "$APPEX/Contents/MacOS/$EXT_BIN" -verify_arch arm64 x86_64
# Test signing; not a Developer ID or notarized release.
codesign --force --sign - --entitlements Extension/Extension.entitlements "$APPEX"
codesign --force --sign - --entitlements Container/Container.entitlements "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
STAGING="$(mktemp -d "$OUT/staging.XXXXXX")"
trap 'rm -rf "$STAGING"' EXIT
ditto "$APP" "$STAGING/HIJLAN Studio.app"
ln -s /Applications "$STAGING/Applications"
DMG="$OUT/HIJLAN-Studio-0.2.2-Universal-TEST.dmg"
hdiutil create -volname "HIJLAN Studio" -srcfolder "$STAGING" -format UDZO -ov "$DMG"
hdiutil verify "$DMG"
shasum -a 256 "$DMG" > "$DMG.sha256"
