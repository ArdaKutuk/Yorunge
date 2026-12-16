#!/bin/bash
# Regenerate original artwork and animation on macOS with clang and ffmpeg (drawtext, libx264).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/Orbit.iconset
clang++ -O3 -std=c++17 -fblocks -ffast-math Scripts/Orbit.cpp -o .build/orbit
render() {
  .build/orbit "$1" "$2" "$3" "$4" | ffmpeg -v error -y -f rawvideo -pix_fmt rgb24 -s "$1x$2" -i pipe:0 -frames:v 1 "$5"
}
render 2400 660 1 1 Resources/Orbit.png
render 1024 1024 1 2 .build/icon.png
cp .build/icon.png Resources/Assets.xcassets/AppIcon.appiconset/Orbit.png
# Rounded superellipse mask, with margin for the macOS Dock.
ffmpeg -v error -y -i .build/icon.png -vf "format=rgba,geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='255*clip(1.5-430*(pow(pow(abs(X-512)/430,5)+pow(abs(Y-512)/430,5),0.2)-1),0,1)'" .build/rounded.png
for size in 16 32 128 256 512; do
  sips -Z "$size" .build/rounded.png --out ".build/Orbit.iconset/icon_${size}x${size}.png" >/dev/null
  sips -Z "$((size*2))" .build/rounded.png --out ".build/Orbit.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns .build/Orbit.iconset -o Resources/Orbit.icns
.build/orbit 1920 1080 108 0 | ffmpeg -v error -y -f rawvideo -pix_fmt rgb24 -framerate 30 -video_size 1920x1080 -i pipe:0 \
  -vf "drawtext=fontfile=/System/Library/Fonts/Supplemental/Arial Bold.ttf:text='Yörünge':fontsize=105:fontcolor=white:x=(w-text_w)/2:y=h*0.739:alpha='clip((t-0.98)*2.1,0,1)',fade=t=in:st=0:d=0.24,fade=t=out:st=3.22:d=0.36,format=yuv420p" \
  -c:v libx264 -preset fast -crf 16 -movflags +faststart -an Resources/Opening.mp4
