#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source Scripts/mac.sh
arch=arm64
macswift -module-name Yorunge {App,Domain,Core,Data,Features,SharedUI}/*.swift -o .build/arm
arch=x86_64
macswift -module-name Yorunge {App,Domain,Core,Data,Features,SharedUI}/*.swift -o .build/intel
bash Scripts/build.sh
stage=$(mktemp -d .build/pack.XXXXXX)
app="$stage/Yörünge.app"
cp -R Build/Yörünge.app "$app"
lipo -create .build/arm .build/intel -output "$app/Contents/MacOS/Yorunge"
for cpu in arm64 x86_64; do lipo -archs "$app/Contents/MacOS/Yorunge" | grep -qw "$cpu"; done
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Yörünge -srcfolder "$stage" -format UDZO Build/Yorunge-macOS.dmg
hdiutil verify Build/Yorunge-macOS.dmg
