#!/bin/bash
# Plays noise to an output, holds it back with PlayApart's own code and compares both, sample by sample. About 30 s, too quiet to
# hear. Run it after changes to SoundDelayer or DelayLine. macOS asks once whether "Delay Test" may record the Mac's sound.
#   ./test-delay.sh ["<output>" [<delay> [<seconds>]]]
set -euo pipefail
cd "$(dirname "$0")"
OUTPUT=${1:-$(system_profiler SPAudioDataType -json | plutil -extract SPAudioDataType.0._items json -o - - | grep -oE '"_name":"[^"]*Speakers"' | head -1 | cut -d'"' -f4)}
DELAY=${2:-0.5}; SECONDS_LONG=${3:-15}; VOLUME=0.003; SPARE=5
DIR=.build/delay-test; APP="$DIR/Delay Test.app"; TOOL="$APP/Contents/MacOS/delay-test"; IDENTITY=${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')}
rm -rf "$DIR"; mkdir -p "$APP/Contents/MacOS" "$DIR/src"
for file in Sources/PlayApartCore/*.swift Sources/PlayApart/SoundDelayer.swift Sources/PlayApart/AudioOutputs.swift; do sed '/^import PlayApartCore$/d' "$file" > "$DIR/src/$(basename "$file")"; done
cp tools/delay-test.swift "$DIR/src/main.swift"
swiftc -O -suppress-warnings "$DIR"/src/*.swift -o "$TOOL"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.hoahoang.soundsplit.delaytest</string>
<key>CFBundleExecutable</key><string>delay-test</string><key>CFBundleName</key><string>Delay Test</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/>
<key>NSAudioCaptureUsageDescription</key><string>Compares the held-back sound with the original.</string></dict></plist>
PLIST
codesign -f -s "${IDENTITY:--}" "$APP" 2> /dev/null
run() { open -g -n "$APP" --args "$@"; }   # through "open", so that macOS asks for this app and not for the terminal
"$TOOL" noise "$DIR/noise.wav" "$((SECONDS_LONG + SPARE))"
run hold "$OUTPUT" "$DELAY" "$((SECONDS_LONG + 2 * SPARE))"; sleep 1; holder=$(pgrep -n -f "delay-test hold")
"$TOOL" play "$OUTPUT" "$DIR/noise.wav" "$SECONDS_LONG" "$VOLUME" & player=$!
sleep 0.5; run record "$OUTPUT" "$PWD/$DIR/played" "$((SECONDS_LONG + SPARE))" "$player"; run record "$OUTPUT" "$PWD/$DIR/held" "$((SECONDS_LONG + SPARE))" "$holder"
wait "$player"; for _ in $(seq 1 $((2 * SPARE))); do [ -s "$DIR/played" ] && [ -s "$DIR/held" ] && break; sleep 1; done
echo "$OUTPUT, $DELAY s:"; "$TOOL" compare "$DIR/played" "$DIR/held" "$VOLUME"
