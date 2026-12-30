#!/usr/bin/env bash
# Runs the tests that draw with Flutter GPU, vmap's own and vmap_scene's, on a
# Mac or Linux. Naming their files spares compiling all the others, which
# `flutter test --tags gpu` loads to read their tags.
#
#     tool/gpu_tests.sh            all of them
#     tool/gpu_tests.sh moving     those whose file's name holds "moving"
#
# PART=2/6 runs the second of six parts, see tool/part_of_tests.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
jobs=$(getconf _NPROCESSORS_ONLN)

part=${PART:-1/1}
named() { grep -lE "'gpu'" "$@" | grep -- "$name" || true; }
name=${1:-}
scene=$(named vmap_scene/test/*_test.dart)
files=$({
  named test/*_test.dart
  [ -z "$scene" ] || echo vmap_scene
} | tool/part_of_tests.sh "$part")
if [ -z "$files" ]; then
  echo "No GPU test is named like ${1:-}, or is left for part $part."
  exit 1
fi

failed=0
for package in . vmap_scene; do
  if [ $package = . ]; then
    own=$(grep '^test/' <<<"$files" || true)
  else
    own=$(grep -qx "$package" <<<"$files" && sed "s|^$package/||" <<<"$scene" || true)
  fi
  [ -n "$own" ] || continue
  # shellcheck disable=SC2086
  (cd "$package" && flutter test --enable-impeller --enable-flutter-gpu \
    --tags gpu -j "$jobs" $own) || failed=1
done
exit $failed
