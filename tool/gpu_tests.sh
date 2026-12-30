#!/usr/bin/env bash
# Runs the tests that draw with Flutter GPU, vmap's own and vmap_scene's, on a
# Mac or Linux. Naming their files spares compiling all the others, which
# `flutter test --tags gpu` loads to read their tags.
#
#     tool/gpu_tests.sh            all of them
#     tool/gpu_tests.sh moving     those whose file's name holds "moving"
set -euo pipefail
cd "$(dirname "$0")/.."
jobs=$(getconf _NPROCESSORS_ONLN)

failed=0
found=0
for package in . vmap_scene; do
  files=$(cd "$package" && grep -lE "'gpu'" test/*_test.dart | grep -- "${1:-}" || true)
  [ -n "$files" ] || continue
  found=1
  # shellcheck disable=SC2086
  (cd "$package" && flutter test --enable-impeller --enable-flutter-gpu \
    --tags gpu -j "$jobs" $files) || failed=1
done
if [ "$found" = 0 ]; then
  echo "No GPU test is named like $1."
  exit 1
fi
exit $failed
