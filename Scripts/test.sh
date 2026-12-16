#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/cache Build
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
plugins=()
path="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
if [ -d "$path" ]; then plugins=(-Xswiftc -plugin-path -Xswiftc "$path"); fi
swift test ${plugins[@]+"${plugins[@]}"} --disable-sandbox --cache-path .build/spm --config-path .build/config --security-path .build/security "$@"
