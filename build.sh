#!/bin/sh
# Builds build/TinyASR.app. TOOL is the tinyasr-blood binary (from github.com/mahimairaja/tinyasr.blood releases).
#   TOOL=path/to/tinyasr-blood ./build.sh
# The model is not bundled: the app downloads it from Hugging Face on first launch.
set -eu
cd "$(dirname "$0")"
: "${TOOL:?set TOOL to the tinyasr-blood binary}"
APP="build/TinyASR.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -swift-version 5 -parse-as-library -O -target arm64-apple-macos15.0 -o "$APP/Contents/MacOS/TinyASR" Sources/*.swift
cp Info.plist "$APP/Contents/Info.plist"
iconutil -c icns Resources/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cp Resources/menubar/*.png "$APP/Contents/Resources/"
cp LICENSE NOTICE "$APP/Contents/Resources/"
cp "$TOOL" "$APP/Contents/Resources/tinyasr-blood"
chmod +x "$APP/Contents/Resources/tinyasr-blood"
codesign --force --sign - "$APP/Contents/Resources/tinyasr-blood"
codesign --force --sign - "$APP"
echo "built $APP"
