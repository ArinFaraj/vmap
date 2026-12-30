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
files=$(grep -lE "'gpu'" test/*_test.dart vmap_scene/test/*_test.dart |
  grep -- "${1:-}" | tool/part_of_tests.sh "$part" || true)
if [ -z "$files" ]; then
  echo "No GPU test is named like ${1:-}, or is left for part $part."
  exit 1
fi

failed=0
for package in . vmap_scene; do
  if [ $package = . ]; then
    own=$(grep '^test/' <<<"$files" || true)
  else
    own=$(sed -n "s|^$package/||p" <<<"$files")
  fi
  [ -n "$own" ] || continue
  # shellcheck disable=SC2086
  (cd "$package" && flutter test --enable-impeller --enable-flutter-gpu \
    --tags gpu -j "$jobs" $own) || failed=1
done
exit $failed
