#!/usr/bin/env bash
# Draws the example's test map on the running emulator with older commits.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
adb shell dumpsys SurfaceFlinger | grep -iE 'GLES|MAX_VERTEX' | head -5
git -C "$root" fetch -q --unshallow --tags origin "+refs/heads/*:refs/remotes/origin/*"
for ref in "$@"; do
  dir="$RUNNER_TEMP/$ref"
  mkdir -p "$dir"
  git -C "$root" archive "$ref" | tar x -C "$dir"
  cp -r "$root/example/integration_test" "$root/example/pubspec.yaml" "$dir/example/"
  (cd "$dir" && flutter pub get && dart run tool/build_web_worker.dart) >/dev/null 2>&1
  adb logcat -c
  echo "== $ref"
  (cd "$dir/example" && flutter test integration_test -d emulator-5554) | grep map_draws:
  adb logcat -d | grep -A4 ERROR: | cut -c1-400 | head -12
done
