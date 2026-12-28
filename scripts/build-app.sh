#!/bin/bash
# Builds build/Boop.app and signs it ad hoc so it runs on this Mac.
set -euo pipefail
cd "$(dirname "$0")/.."

# VERSION sets the version number. UNIVERSAL=1 also builds for Intel Macs, which needs the whole Xcode.
options=(-c release)
if [ -n "${UNIVERSAL:-}" ]; then options+=(--arch arm64 --arch x86_64); fi
swift build "${options[@]}" --product Boop
app="build/Boop.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Boop.icns "$app/Contents/Resources/"
cp "$(swift build "${options[@]}" --show-bin-path)/Boop" "$app/Contents/MacOS/Boop"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Boop</string>
    <key>CFBundleIconFile</key><string>Boop</string>
    <key>CFBundleIdentifier</key><string>app.boop.Boop</string>
    <key>CFBundleName</key><string>Boop</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>Boop shows the current song and its artwork, and lets you control it.</string>
    <key>NSCalendarsUsageDescription</key>
    <string>Boop shows your next event in the notch.</string>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>Boop shows your next event in the notch.</string>
</dict>
</plist>
PLIST
if [ -n "${VERSION:-}" ]; then /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$app/Contents/Info.plist"; fi
codesign --force --sign - "$app"
echo "Built $app"
