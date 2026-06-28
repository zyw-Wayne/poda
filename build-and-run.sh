#!/bin/bash
# build-and-run.sh — Build Poda as a .app bundle and launch it.
set -euo pipefail

cd "$(dirname "$0")"

echo "🔨 Building Poda..."
swift build -c release

BINARY="$(swift build -c release --show-bin-path)/Poda"
APP_BUNDLE="/tmp/Poda.app"

echo "📦 Creating .app bundle at $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/Poda"

# Copy resources (not Info.plist — that goes in Contents/, not Contents/Resources/)
if [ -d "Sources/Resources" ]; then
    cp "Sources/Resources/Localizable.xcstrings" "$APP_BUNDLE/Contents/Resources/" 2>/dev/null || true
    cp -r "Sources/Resources/Assets.xcassets" "$APP_BUNDLE/Contents/Resources/" 2>/dev/null || true
fi
# Copy Info.plist from project root
if [ -f "Info.plist" ]; then
    cp "Info.plist" "$APP_BUNDLE/Contents/Info.plist"
fi

# Kill old instance
pkill -f "/tmp/Poda.app" 2>/dev/null || true
sleep 1

echo "🚀 Launching Poda..."
open "$APP_BUNDLE"
echo "✅ Poda launched! Look for the ⏱️ icon in your menu bar."
