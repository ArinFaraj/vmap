#!/usr/bin/env bash
# Draws the example's map on a running Android emulator. Android may start the
# app's activity a second time soon after it boots, which leaves flutter test
# waiting for the first one, so a run without an answer is tried once more.
set -uo pipefail
cd "$(dirname "$0")/../example"
out="${RUNNER_TEMP:-/tmp}/draws.txt"
for try in 1 2; do
  timeout 300 flutter test integration_test -d "${1:-emulator-5554}" | tee "$out"
  code=${PIPESTATUS[0]}
  [ "$code" = 124 ] || break
  echo "No answer in five minutes."
done
if [ "$code" != 0 ]; then
  adb logcat -d | grep -iE 'flutter|impeller' | grep -A4 ERROR: | cut -c1-400 | head -200
fi
exit "$code"
