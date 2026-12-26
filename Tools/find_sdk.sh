#!/bin/bash
set -eu
# Locate the genuine SDK supplied by Apple, not a stub or reimplementation.
if [ -n "${HIJLAN_SDK_FRAMEWORK_DIR:-}" ] && [ -d "$HIJLAN_SDK_FRAMEWORK_DIR/ProExtensionHost.framework" ]; then
  printf '%s\n' "$HIJLAN_SDK_FRAMEWORK_DIR"; exit 0
fi
for base in /Library/Developer/Frameworks /Library/Frameworks /Library/Developer "$HOME/Library/Developer" "$HOME/Library/Frameworks"; do
  if [ -d "$base/ProExtensionHost.framework" ]; then printf '%s\n' "$base"; exit 0; fi
  if [ -d "$base" ]; then
    found="$(find "$base" -name ProExtensionHost.framework -type d -print -quit 2>/dev/null || true)"
    if [ -n "$found" ]; then dirname "$found";exit 0;fi
  fi
done
exit 1
