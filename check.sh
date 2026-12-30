#!/bin/sh
# Checks the built app end to end: speaks a few sentences with macOS's own voice, feeds them to
# captions and to dictation through the real engine, and looks for the words.
#   ./build.sh && ./check.sh
set -eu
cd "$(dirname "$0")"
APP="${APP:-build/TinyASR.app}/Contents/MacOS/TinyASR"
[ -x "$APP" ] || { echo "build the app first: TOOL=... ./build.sh"; exit 1; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
say -o "$T/a.wav" --data-format=LEI16@16000 "Thank you for calling. Your refund is on its way. Have a good day."
run() { # name, seconds, env...
  name=$1; secs=$2; shift 2
  env TINYASR_LOG="$T/$name.log" "$@" "$APP" & pid=$!
  sleep "$secs"; kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true
}
run captions 14 TINYASR_CAPTIONS=1 TINYASR_WAV="$T/a.wav"
run dictation 14 TINYASR_DICTATE_WAV="$T/a.wav"
ok=1
grep -qi "refund" "$T/captions.log" && echo "captions:  ok   $(grep ' cap C ' "$T/captions.log" | cut -d' ' -f4- | tr '\n' ' ')" || { echo "captions:  FAIL"; ok=0; }
grep -qi "refund" "$T/dictation.log" && grep -q "dictation done" "$T/dictation.log" \
  && echo "dictation: ok   $(grep 'dictation done' "$T/dictation.log" | cut -d' ' -f3-)" || { echo "dictation: FAIL"; ok=0; }
[ $ok = 1 ]
