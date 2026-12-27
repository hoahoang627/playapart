#!/bin/sh
# Says whether the installed app itself may press Control Center's buttons. Started from Terminal directly, SoundSplit would
# use Terminal's permission and prove nothing about the menu: macOS starts it here, as it does for a click.
set -eu
ANSWER_SECONDS=8
APP="${1:-$HOME/Applications/SoundSplit.app}"
[ -d "$APP" ] || APP=/Applications/SoundSplit.app
[ -d "$APP" ] || { echo "SoundSplit isn't installed" >&2; exit 2; }
ANSWER=$(mktemp); trap 'rm -f "$ANSWER"' EXIT
open -n -g --stdout "$ANSWER" "$APP" --args --permission   # not -W: the app is often gone before open can wait for it
for _ in $(seq 1 "$ANSWER_SECONDS"); do [ -s "$ANSWER" ] && break; sleep 1; done
[ -s "$ANSWER" ] || { echo "no answer: is this SoundSplit older than 1.0.1?" >&2; exit 2; }
cat "$ANSWER"
grep -qx "Allowed" "$ANSWER"
