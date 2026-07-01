#!/bin/bash
# build-and-run.sh — Build Poda, install to /Applications, and launch.
set -euo pipefail

cd "$(dirname "$0")"

echo "🔨 Building Poda..."
swift build -c release

BINARY="$(swift build -c release --show-bin-path)/Poda"
APP_BUNDLE="/Applications/Poda.app"

echo "📦 Installing to $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/Poda"

# Copy resources
if [ -d "Sources/Resources" ]; then
    cp "Sources/Resources/Localizable.xcstrings" "$APP_BUNDLE/Contents/Resources/" 2>/dev/null || true
    # Copy compiled .icns for App Icon (macOS native format)
    if [ -f "Sources/Resources/icon.icns" ]; then
        cp "Sources/Resources/icon.icns" "$APP_BUNDLE/Contents/Resources/"
    fi
    # Copy sound files
    if [ -d "Sources/Resources/Sounds" ]; then
        cp Sources/Resources/Sounds/*.aac "$APP_BUNDLE/Contents/Resources/" 2>/dev/null || true
    fi
fi
# Copy Info.plist
if [ -f "Info.plist" ]; then
    cp "Info.plist" "$APP_BUNDLE/Contents/Info.plist"
fi

# Ad-hoc code sign so macOS recognizes the bundle
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

# Kill old instance
pkill -f "/Applications/Poda.app" 2>/dev/null || true
sleep 1

echo "🚀 Launching Poda..."
open "$APP_BUNDLE"
echo ""
echo "✅ Poda installed to /Applications/Poda.app"
echo "   Look for the ⏱️ icon in your menu bar."
echo ""
echo "💡 First launch: check System Settings → Notifications → Poda"
echo "   to allow notification alerts."
