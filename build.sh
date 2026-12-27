#!/bin/bash
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")"
tmp=$(mktemp -d "./.build.XXXXXXXX")
dest="$tmp/BrewedUI.app/Contents"
mkdir -p "$dest/MacOS" "$dest/Resources"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/App.iconset"
swift Icon.swift "$tmp/App.iconset"
iconutil -c icns "$tmp/App.iconset" -o "$dest/Resources/App.icns"
cat > "$dest/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>BrewedUI</string>
<key>CFBundleIdentifier</key><string>local.brewedui.desktop</string>
<key>CFBundleName</key><string>BrewedUI</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>App</string>
<key>CFBundleShortVersionString</key><string>0.6.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
swiftc -O -swift-version 6 -warnings-as-errors -target arm64-apple-macos14 -parse-as-library App.swift Discovery.swift DiscoveryView.swift Controls.swift Health.swift Management.swift HealthView.swift Popover.swift Settings.swift Schedule.swift Library.swift Runner.swift Policy.swift Brew.swift -o "$dest/MacOS/BrewedUI"
codesign --force --options runtime --sign - "$tmp/BrewedUI.app"
codesign --verify --strict "$tmp/BrewedUI.app"
test "$(lipo -archs "$dest/MacOS/BrewedUI")" = arm64
if [[ -e BrewedUI.app ]]; then
    mv BrewedUI.app "$tmp/previous.app"
fi
if ! mv "$tmp/BrewedUI.app" .; then
    mv "$tmp/previous.app" .
    exit 1
fi
