#!/usr/bin/env bash
# Draws the example's maps on a running Android emulator: one that needs no
# network, then flat, tilted and globe views over real tiles. Android may start
# the app's activity a second time soon after it boots, which leaves flutter
# test waiting for the first one, so a run without an answer is tried once more.
# An emulator that is gone fails at once, as the map can take it down.
#
#     tool/draw_on_emulator.sh [device]
set -uo pipefail
cd "$(dirname "$0")/../example"
device="${1:-emulator-5554}"
out="${RUNNER_TEMP:-/tmp}/draws.txt"
: >"$out"

# Without a limit a call waits for ever once the emulator is gone.
shell() { timeout 30 adb -s "$device" shell "$@"; }

# One that has just started is busy for minutes.
sleep 20
for _ in $(seq 1 18); do
  load=$(shell cat /proc/loadavg | cut -d. -f1)
  [ "${load:-9}" -lt 4 ] && break
  sleep 10
done

draw() {
  local code try
  for try in 1 2; do
    timeout "$2" flutter test "integration_test/$1" -d "$device" | tee -a "$out"
    code=${PIPESTATUS[0]}
    if ! shell true; then
      echo "The emulator is gone after $1."
      return 1
    fi
    # flutter test ends with 79 when no test ran.
    [ "$code" = 124 ] || [ "$code" = 79 ] || break
    echo "No answer from $1: $code, 124 is after $2 seconds."
  done
  if [ "$code" != 0 ]; then
    timeout 60 adb -s "$device" logcat -d | grep -iE 'flutter|impeller|F DEBUG' |
      grep -iE -A4 'ERROR:|F DEBUG' | cut -c1-400 | head -200
  fi
  return "$code"
}

draw map_draws_test.dart 300 && draw views_test.dart 720
