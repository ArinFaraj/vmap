#!/usr/bin/env bash
# Runs what CI's check job runs: formatting, the analyzer, the tests of the
# package, the flutter_map adapter and the example, the code in the guides, what
# `dart fix` makes of old code, and the publish dry runs.
#
#     tool/check.sh          everything
#     tool/check.sh --gpu    also the tests that draw with Flutter GPU (macOS, Linux)
set -euo pipefail
cd "$(dirname "$0")/.."

for dir in . vmap_flutter_map vmap_scene vmap_scene/example example bench demo; do
  flutter pub get --directory "$dir" >/dev/null
done
dart run tool/build_web_worker.dart
dart format --output=none --set-exit-if-changed \
  lib test tool bench/lib example/lib example/test \
  example/integration_test demo/lib vmap_flutter_map vmap_scene
flutter analyze
flutter test
(cd vmap_flutter_map && flutter test)
(cd vmap_scene && flutter test)
(cd example && flutter test)
dart run tool/check_guides.dart
dart run tool/check_fixes.dart
if [ "${1:-}" = "--gpu" ]; then
  flutter test --enable-impeller --enable-flutter-gpu --tags gpu
  (cd vmap_scene && flutter test --enable-impeller --enable-flutter-gpu --tags gpu)
fi
dart pub publish --dry-run
tool/adapter_package.sh
