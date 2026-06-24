#!/bin/bash
# Construit AppMixer.app (menu-bar) à partir du package Swift, puis le signe en ad-hoc.
set -euo pipefail
cd "$(dirname "$0")"

CONFIG="${1:-release}"
APP_NAME="AppMixer"
BUNDLE_ID="com.appmixer.AppMixer"
BUILD_DIR=".build/$CONFIG"
APP="$BUILD_DIR/$APP_NAME.app"

echo "▸ Compilation ($CONFIG)…"
swift build -c "$CONFIG"

echo "▸ Assemblage du bundle .app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILD_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleDisplayName</key><string>AppMixer</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>1.0</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>LSMinimumSystemVersion</key><string>14.2</string>
    <key>LSUIElement</key><true/>
    <key>NSAudioCaptureUsageDescription</key>
    <string>AppMixer capte le son des applications pour vous permettre d'en régler le volume individuellement.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>AppMixer a besoin d'accéder à l'audio des applications pour le mélangeur.</string>
</dict>
</plist>
PLIST

cat > "$BUILD_DIR/$APP_NAME.entitlements" <<ENT
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.device.audio-input</key><true/>
</dict>
</plist>
ENT

echo "▸ Signature ad-hoc…"
codesign --force --deep --sign - \
    --entitlements "$BUILD_DIR/$APP_NAME.entitlements" \
    "$APP"

echo "✓ Prêt : $APP"
echo "  Lance-le avec :  open \"$APP\""
