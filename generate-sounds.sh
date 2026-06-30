#!/bin/bash
# generate-sounds.sh — Convert source recordings from ../sounds/ to AAC with seamless loop.
set -euo pipefail

cd "$(dirname "$0")/Sources/Resources/Sounds"
SRC="/Users/wei/Code/VibeCoding/Poda/sounds"

echo "🎵 Converting real recordings to AAC with fade for seamless loop..."
mkdir -p .tmp

# Source file mapping
declare -A MAP
MAP[forest]="nils_vega-birds-singing-in-early-summer-359446.mp3"
MAP[campfire]="soundreality-bonfire-in-the-spring-forest-327436.mp3"
MAP[stream]="nils_vega-forest-river-sammer-450696.mp3"
MAP[thunderstorm]="kanematsutei-strong-rain-145334.mp3"
MAP[ocean]="rmultimediaeu-ocean-waves-sound-01-321570.mp3"

for name in forest campfire stream thunderstorm ocean; do
    src="${MAP[$name]}"
    echo "  $name ← $src"
    ffmpeg -y -i "$SRC/$src" \
      -af "afade=t=in:ss=0:d=0.5,afade=t=out:st=299.5:d=0.5" \
      -ac 1 -ar 44100 -b:a 96k -t 300 \
      ".tmp/$name.aac" 2>/dev/null
done

mv .tmp/*.aac . && rmdir .tmp
echo "✅ Done"
ls -lh *.aac
