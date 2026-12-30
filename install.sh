#!/bin/sh
# Tests, builds and installs PlayApart into ~/Applications, then opens it. "./install.sh --remove" takes it off again.
set -eu
cd "$(dirname "$0")"
APP_NAME=PlayApart; BUNDLE_ID=com.hoahoang.soundsplit; INSTALLED="$HOME/Applications/$APP_NAME.app"
OLD_NAME=SoundSplit; OLD="$HOME/Applications/$OLD_NAME.app"
QUIT_SECONDS=5

quit_running() {   # the app's folder, and its name
  # By its full path, so that nothing else with a similar name is stopped.
  pids=$(ps -axo pid=,comm= | awk -v exe="$1/Contents/MacOS/$2" '{ pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == exe) print pid }')
  [ -z "$pids" ] && return 0
  kill $pids 2>/dev/null || true
  for _ in $(seq 1 "$QUIT_SECONDS"); do kill -0 $pids 2>/dev/null || return 0; sleep 1; done
  echo "$2 is still running: quit it from its menu, then try again" >&2; exit 1
}

if [ "${1:-}" = "--remove" ]; then
  "$INSTALLED/Contents/MacOS/$APP_NAME" --helper off > /dev/null 2>&1 || true   # takes the admin helper off macOS's list
  quit_running "$INSTALLED" "$APP_NAME"; rm -rf "$INSTALLED"; defaults delete "$BUNDLE_ID" 2>/dev/null || true
  echo "removed $INSTALLED and its settings"; exit 0
fi
./test.sh
./build.sh
quit_running "$INSTALLED" "$APP_NAME"
# The same app under its first name. Another app can have that name too: only ours has our id.
if [ "$(defaults read "$OLD/Contents/Info" CFBundleIdentifier 2>/dev/null)" = "$BUNDLE_ID" ]; then quit_running "$OLD" "$OLD_NAME"; rm -rf "$OLD"; fi
mkdir -p "$HOME/Applications"
rm -rf "$INSTALLED"
ditto ".build/$APP_NAME.app" "$INSTALLED"
open "$INSTALLED"
echo "installed $INSTALLED: look for the speaker icon in the menu bar"
