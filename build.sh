#!/bin/zsh
# Builds EdgeSlide.app (release, ad-hoc signed) into ./build
set -euo pipefail
cd "$(dirname "$0")"
VERSION=$(tr -d '[:space:]' < Resources/VERSION)
ARCHS=(--arch arm64 --arch x86_64)
swift build -c release "${ARCHS[@]}"
BIN=$(swift build -c release "${ARCHS[@]}" --show-bin-path)/EdgeSlide
APP=build/EdgeSlide.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/EdgeSlide"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>EdgeSlide</string>
  <key>CFBundleIdentifier</key><string>local.edgeslide.app</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>EdgeSlide</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>local.edgeslide.preset</string><key>CFBundleURLSchemes</key><array><string>edgeslide</string></array></dict></array>
  <key>NSAppleEventsUsageDescription</key><string>EdgeSlide seeks the video in your browser so sliding the bottom edge scrubs smoothly.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
