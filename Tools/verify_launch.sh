#!/bin/bash
# Validate the actual delivered disk image, not merely the build tree.
set -euo pipefail
cd "$(dirname "$0")/.."
TEMP="$(mktemp -d)"
MOUNT="$TEMP/mount"
mkdir -p "$MOUNT" "$TEMP/Installed"
cleanup(){ hdiutil detach "$MOUNT" -force >/dev/null 2>&1 || true; rm -rf "$TEMP"; }
trap cleanup EXIT
hdiutil attach "build-ci/HIJLAN-Studio-0.2.1-Universal-TEST.dmg" -readonly -nobrowse -mountpoint "$MOUNT"
APP="$TEMP/Installed/HIJLAN Studio.app"
ditto "$MOUNT/HIJLAN Studio.app" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
BIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
python3 - "$APP/Contents/MacOS/$BIN" <<'PY'
import subprocess,sys
try:
    p=subprocess.run([sys.argv[1],"--hijlan-launch-check"],capture_output=True,text=True,timeout=45)
except subprocess.TimeoutExpired:
    raise SystemExit("App launch timed out. App window startup failed or runner lacks a GUI session.")
print(p.stdout)
print(p.stderr)
if p.returncode or "HIJLAN_LAUNCH_OK" not in p.stdout:
    raise SystemExit(f"App launch check failed (exit {p.returncode}).")
PY
echo "The mounted, copied, signed DMG's app successfully initialized AppKit, showed a window, and located its workflow extension."
