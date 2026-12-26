#!/bin/bash
# Install an exact user-supplied Apple installer from the runner temporary directory.
set -euo pipefail
cd "$(dirname "$0")/.."
test "$(uname -s)" = Darwin
temp="$(mktemp -d)"
mountpoint="$temp/mount"
mkdir -p "$mountpoint"
cleanup(){ hdiutil detach "$mountpoint" -force >/dev/null 2>&1 || true; rm -rf "$temp"; }
trap cleanup EXIT
dmg="${1:?Expected SDK disk image in runner temporary directory}"
test -f "$dmg"
actual="$(shasum -a 256 "$dmg" | awk '{print $1}')"
test "$actual" = "fbd245c2d1439a93b86284cce2b6bb028fddea90d76aa4960d48502fa05c376a" || { echo 'SDK checksum mismatch';exit 1; }
hdiutil verify "$dmg"
hdiutil attach "$dmg" -readonly -nobrowse -mountpoint "$mountpoint"
pkg="$(find "$mountpoint" -maxdepth 3 -name '*.pkg' -print -quit)"
test -n "$pkg" && test -f "$pkg"
# Apple-signed package check; no bypass of package trust or Gatekeeper.
signature="$(pkgutil --check-signature "$pkg")"
printf '%s\n' "$signature"
printf '%s\n' "$signature" | grep -qi 'Apple'
sudo installer -pkg "$pkg" -target /
root="$(bash Tools/find_sdk.sh)"
echo "SDK installed: $root"
# Check the supplied static entry library includes both target architectures.
lipo -verify_arch x86_64 arm64 "$root/usr/lib/libProExtension.a"
