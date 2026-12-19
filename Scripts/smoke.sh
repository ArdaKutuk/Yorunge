#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source Scripts/mac.sh
sed -e "/^@main struct YorungeApp/,/^}/d" App/Yorunge.swift > .build/Root.swift
macswift App/BookModel.swift .build/Root.swift {Domain,Core,Data,Features,SharedUI}/*.swift Scripts/Smoke.swift -o .build/render
cp Resources/Travel.png .build/Travel.png
.build/render -UITest -appearance Sistem -displayName ""
macswift SharedUI/Opening.swift Scripts/Playback.swift -o .build/playback
.build/playback
