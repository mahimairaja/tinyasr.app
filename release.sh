#!/bin/sh
# Packs a built app for a GitHub release: a DMG to drag into Applications, a zip, and their checksums.
#   ./build.sh && ./release.sh        (writes build/release/)
set -eu
cd "$(dirname "$0")"
APP="${APP:-build/TinyASR.app}"
V=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
OUT=build/release; rm -rf "$OUT"; mkdir -p "$OUT/dmg"
codesign --verify --deep --strict "$APP"
ditto "$APP" "$OUT/dmg/TinyASR.app"
ln -s /Applications "$OUT/dmg/Applications"
hdiutil create -quiet -volname "TinyASR $V" -srcfolder "$OUT/dmg" -fs HFS+ -format UDZO -ov "$OUT/TinyASR-$V.dmg"
rm -rf "$OUT/dmg"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT/TinyASR-$V.zip"
(cd "$OUT" && shasum -a 256 TinyASR-$V.dmg TinyASR-$V.zip > SHA256SUMS && cat SHA256SUMS)
