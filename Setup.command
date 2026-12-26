#!/bin/bash
# Open project for configuration. No compilation, installation, or signing is performed.
set -eu
cd "$(dirname "$0")"
if [ "$(uname -s)" != Darwin ]; then echo "This project needs macOS and Xcode."; exit 1; fi
if ! xcodebuild -version >/dev/null 2>&1; then echo "Install full Xcode and select it with xcode-select."; exit 1; fi
if ! command -v python3 >/dev/null; then echo "Install Python 3 or configure Local.xcconfig manually."; exit 1; fi
sdk=""
if [ "${1:-}" != "" ]; then sdk="$1"; else
  for base in /Library/Developer/Frameworks /Library/Frameworks "$HOME/Library/Developer" "$HOME/Library/Frameworks"; do
    if [ -d "$base/ProExtensionHost.framework" ]; then sdk="$base"; break; fi
    if [ -d "$base" ]; then f="$(find "$base" -name ProExtensionHost.framework -type d -print -quit 2>/dev/null || true)"; if [ -n "$f" ]; then sdk="$(dirname "$f")"; break; fi; fi
  done
fi
if [ -n "$sdk" ] && [ -d "$sdk/ProExtensionHost.framework" ]; then
  python3 - "$sdk" <<'PY'
import sys,re,pathlib
p=pathlib.Path("Local.xcconfig")
s=p.read_text()
# XCConfig comments use //; refuse ambiguous values.
if any(x in sys.argv[1] for x in ("\n","\r","//")):
 raise SystemExit("Configure the framework path manually in Local.xcconfig.")
s=re.sub(r"(?m)^HIJLAN_SDK_FRAMEWORK_DIR = .*",lambda _: 'HIJLAN_SDK_FRAMEWORK_DIR = '+sys.argv[1],s)
p.write_text(s)
PY
  echo "SDK framework path configured."
else
  echo "Apple Workflow Extension SDK framework not found. Install it, or set HIJLAN_SDK_FRAMEWORK_DIR manually in Local.xcconfig."
fi
open "HIJLAN Studio.xcodeproj"
echo "Select your signing team for BOTH targets. Use the Apple SDK template if any SDK-specific configuration differs."
