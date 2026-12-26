#!/bin/bash
# Developer/test DMG only; never substitute a standalone app if the real extension cannot be built.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname -s)" = Darwin ] || { echo "macOS required."; exit 1; }
SDK_DIR="$(bash Tools/find_sdk.sh)" || { echo "Apple's Workflow Extension SDK not installed. See README.";exit 78; }
# The installed SDK's framework is mandatory; SDK files aren't copied into the public repo.
# Apple SDK revisions may differ. Determine the actual framework that exports the documented
# service entry, rather than inventing an entry point.
FLAGS='$(inherited) -framework ProExtensionHost'
entry=""
for path in "$SDK_DIR"/*.framework; do
  [ -d "$path" ] || continue
  name="$(basename "$path" .framework)"
  binary="$path/$name"
  if [ -f "$binary" ] && nm -gU "$binary" 2>/dev/null | grep ' _ProExtensionMain$' >/dev/null; then
    entry="$name"; break
  fi
done
if [ -z "$entry" ]; then
  echo "SDK service entry framework not detected. Compare with the installed Apple Workflow Extension Xcode template."
  exit 78
fi
if [ "$entry" != ProExtensionHost ]; then FLAGS="$FLAGS -framework $entry";fi
FLAGS="$FLAGS -e _ProExtensionMain"
export HIJLAN_LINK_FLAGS="$FLAGS"
# Configure the actual SDK path and entry flags solely for the extension target.
python3 - "$SDK_DIR" <<'PY'
from pathlib import Path
import sys,re,os
p=Path("Local.xcconfig")
s=p.read_text()
sdk=sys.argv[1]
if "\n" in sdk or "\r" in sdk or "//" in sdk: raise SystemExit("Unsupported SDK path")
s=re.sub(r"(?m)^HIJLAN_SDK_FRAMEWORK_DIR = .*",lambda _: "HIJLAN_SDK_FRAMEWORK_DIR = "+sdk,s)
s+="\nHIJLAN_SDK_LINK_FLAGS = "+os.environ["HIJLAN_LINK_FLAGS"]+"\n"
p.write_text(s)
PY
OUT="$PWD/build-ci"
mkdir -p "$OUT"
xcodebuild -project "HIJLAN Studio.xcodeproj" -scheme "HIJLAN Studio" -configuration Release -destination "generic/platform=macOS" -derivedDataPath "$OUT/Derived" CODE_SIGNING_ALLOWED=NO ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
APP="$OUT/Derived/Build/Products/Release/HIJLAN Studio.app"
APPEX="$APP/Contents/PlugIns/HIJLAN Studio Extension.appex"
test -d "$APPEX"
test -f "$APPEX/Contents/Info.plist"
APP_BIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
EXT_BIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APPEX/Contents/Info.plist")"
lipo -verify_arch arm64 x86_64 "$APP/Contents/MacOS/$APP_BIN"
lipo -verify_arch arm64 x86_64 "$APPEX/Contents/MacOS/$EXT_BIN"
# Test signing; not a Developer ID or notarized release.
codesign --force --sign - --entitlements Extension/Extension.entitlements "$APPEX"
codesign --force --sign - --entitlements Container/Container.entitlements "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
STAGING="$OUT/staging"; mkdir -p "$STAGING"
ditto "$APP" "$STAGING/HIJLAN Studio.app"
ln -s /Applications "$STAGING/Applications"
DMG="$OUT/HIJLAN-Studio-0.2-Universal-TEST.dmg"
hdiutil create -volname "HIJLAN Studio" -srcfolder "$STAGING" -format UDZO -ov "$DMG"
hdiutil verify "$DMG"
shasum -a 256 "$DMG" > "$DMG.sha256"
