#!/bin/sh
# Tests, builds and installs SoundSplit into ~/Applications, then opens it. "./install.sh --remove" takes it off again.
set -eu
cd "$(dirname "$0")"
APP_NAME=SoundSplit; BUNDLE_ID=com.hoahoang.soundsplit; INSTALLED="$HOME/Applications/$APP_NAME.app"
QUIT_SECONDS=5

quit_running() {
  # By its full path, so that nothing else with a similar name is stopped.
  pids=$(ps -axo pid=,comm= | awk -v exe="$INSTALLED/Contents/MacOS/$APP_NAME" '{ pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == exe) print pid }')
  [ -z "$pids" ] && return 0
  kill $pids 2>/dev/null || true
  for _ in $(seq 1 "$QUIT_SECONDS"); do kill -0 $pids 2>/dev/null || return 0; sleep 1; done
  echo "$APP_NAME is still running: quit it from its menu, then try again" >&2; exit 1
}

if [ "${1:-}" = "--remove" ]; then
  "$INSTALLED/Contents/MacOS/$APP_NAME" --helper off > /dev/null 2>&1 || true   # takes the admin helper off macOS's list
  quit_running; rm -rf "$INSTALLED"; defaults delete "$BUNDLE_ID" 2>/dev/null || true
  echo "removed $INSTALLED and its settings"; exit 0
fi
./test.sh
./build.sh
quit_running
mkdir -p "$HOME/Applications"
rm -rf "$INSTALLED"
ditto ".build/$APP_NAME.app" "$INSTALLED"
open "$INSTALLED"
echo "installed $INSTALLED: look for the speaker icon in the menu bar"
