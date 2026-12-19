#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source Scripts/mac.sh
app=Build/Yörünge.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
macswift -module-name Yorunge {App,Domain,Core,Data,Features,SharedUI}/*.swift -o "$app/MacOS/Yorunge"
cp Resources/Holidays.json Resources/Orbit.png Resources/Travel.png Resources/Opening.mp4 Resources/Orbit.icns "$app/Resources/"
cp Resources/Mac.plist "$app/Info.plist"
codesign --force --sign - Build/Yörünge.app
codesign --verify --strict Build/Yörünge.app
