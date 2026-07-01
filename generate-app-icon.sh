#!/bin/bash
# generate-app-icon.sh — Generate Poda App Icon .icns from 1024×1024 PNG
set -euo pipefail

cd "$(dirname "$0")"

SRC_PNG="Sources/Resources/icon.png"
ICONSET_DIR="/tmp/Poda.iconset"
OUTPUT_ICNS="Sources/Resources/icon.icns"

if [ ! -f "$SRC_PNG" ]; then
    echo "❌ Source PNG not found at $SRC_PNG"
    exit 1
fi

echo "🖼️  Generating .icns from $SRC_PNG..."

rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

# Standard macOS icon sizes
sips -z 16 16   "$SRC_PNG" --out "$ICONSET_DIR/icon_16x16.png"      > /dev/null 2>&1
sips -z 32 32   "$SRC_PNG" --out "$ICONSET_DIR/icon_16x16@2x.png"   > /dev/null 2>&1
sips -z 32 32   "$SRC_PNG" --out "$ICONSET_DIR/icon_32x32.png"      > /dev/null 2>&1
sips -z 64 64   "$SRC_PNG" --out "$ICONSET_DIR/icon_32x32@2x.png"   > /dev/null 2>&1
sips -z 128 128 "$SRC_PNG" --out "$ICONSET_DIR/icon_128x128.png"    > /dev/null 2>&1
sips -z 256 256 "$SRC_PNG" --out "$ICONSET_DIR/icon_128x128@2x.png" > /dev/null 2>&1
sips -z 256 256 "$SRC_PNG" --out "$ICONSET_DIR/icon_256x256.png"    > /dev/null 2>&1
sips -z 512 512 "$SRC_PNG" --out "$ICONSET_DIR/icon_256x256@2x.png" > /dev/null 2>&1
sips -z 512 512 "$SRC_PNG" --out "$ICONSET_DIR/icon_512x512.png"    > /dev/null 2>&1
cp "$SRC_PNG" "$ICONSET_DIR/icon_512x512@2x.png"

# Compile iconset → icns
iconutil -c icns "$ICONSET_DIR" -o "$OUTPUT_ICNS"
rm -rf "$ICONSET_DIR"

echo "✅ .icns generated: $OUTPUT_ICNS"
echo "   Size: $(du -h "$OUTPUT_ICNS" | cut -f1)"
