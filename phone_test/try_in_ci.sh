#!/usr/bin/env bash
# One try of the phone test on the emulator of a CI job, by itself (`play`) or
# with taps on its buttons (`taps`).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
pictures="$RUNNER_TEMP/pictures"
mkdir -p "$pictures"
apk="$(ls "$RUNNER_TEMP"/x64/*.apk)"
if [ "$1" = taps ]; then
  TOUR="$2" OLD="$(ls "$RUNNER_TEMP"/old/*.apk)" \
    "$here/try_on_emulator.sh" "$apk" "$pictures"
else
  # An emulator that has just started is busy for minutes.
  for _ in $(seq 1 18); do
    [ "$(adb shell cat /proc/loadavg | cut -d. -f1)" -lt 4 ] && break
    sleep 10
  done
  adb logcat -G 16M || true
  adb logcat >"$pictures/live.txt" 2>/dev/null &
  "$here/play.py" android --apk "$apk" --tour "$2" --flight --out "$pictures"
fi
