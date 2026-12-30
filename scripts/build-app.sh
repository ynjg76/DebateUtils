#!/bin/bash
# Builds build/DebateUtils.app, signed for use on this Mac only.
# Usage: scripts/build-app.sh [debug]   (debug builds much faster)
set -euo pipefail
cd "$(dirname "$0")/.."
config="${1:-release}"
swift build -c "$config" --product DebateUtils
app=build/DebateUtils.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c "$config" --show-bin-path)/DebateUtils" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>DebateUtils</string>
  <key>CFBundleIdentifier</key><string>io.github.ynjg76.DebateUtils</string>
  <key>CFBundleName</key><string>DebateUtils</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
echo "Built $app"
