#!/usr/bin/env bash
# Plays the tilt steps again and again until the emulator is gone.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
pictures="$RUNNER_TEMP/pictures"
mkdir -p "$pictures"
apk="$(ls "$RUNNER_TEMP"/x64/*.apk)"
for _ in $(seq 1 18); do
  [ "$(adb shell cat /proc/loadavg | cut -d. -f1)" -lt 4 ] && break
  sleep 10
done
for round in $(seq 1 10); do
  timeout 400 "$here/play.py" android --apk "$apk" --tour 1,5,6 --out "$pictures/$round" >"$pictures/$round.txt" 2>&1
  code=$?
  if ! timeout 30 adb shell echo here | grep -q here || ! pgrep -f qemu-system >/dev/null; then
    echo "ROUND $round: GONE at $(grep -E '^[0-9:]{8} ' "$pictures/$round.txt" | tail -1)"
    for _ in $(seq 1 60); do pgrep -f qemu-system >/dev/null || break; sleep 5; done
    exit 0
  fi
  echo "ROUND $round: stands, play.py ended $code"
done
echo "STOOD all rounds"
