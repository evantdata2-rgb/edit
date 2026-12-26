#!/bin/bash
set -eu
root="${HIJLAN_SDK_ROOT:-/Library/Developer/SDKs/WorkflowExtensionSDK.sdk}"
test -f "$root/usr/lib/libProExtension.a"
test -f "$root/usr/include/ProExtension/ProExtension.h"
test -e "$root/Library/Frameworks/ProExtensionHost.framework/ProExtensionHost.tbd"
printf '%s\n' "$root"
