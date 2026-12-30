#!/usr/bin/env bash
# Runs what CI's check job runs: formatting, the analyzer, the tests of the
# package, the flutter_map adapter and the example, the code in the guides, what
# `dart fix` makes of old code, and the publish dry runs. Three lines of work
# go side by side; each check says how long it took, and one that fails shows
# what it said.
#
#     tool/check.sh                    everything
#     tool/check.sh --gpu              also the tests that draw with Flutter GPU
#                                      (macOS, Linux)
#     tool/check.sh --changed [ref]    only what the changes since ref can break,
#                                      origin/main when not given, with the GPU
#                                      tests when the engine changed
#     tool/check.sh --only unit        one of the three lines: unit, code or
#                                      guides. PART=1/2 is the first of two parts
#                                      of the unit tests, see tool/part_of_tests.sh
set -euo pipefail
cd "$(dirname "$0")/.."

gpu=false
changed=
only=
while (($#)); do
  case $1 in
    --gpu) gpu=true ;;
    --only) only=$2 && shift ;;
    --changed)
      changed=origin/main
      if [ -n "${2:-}" ] && [ "${2#--}" = "$2" ]; then changed=$2 && shift; fi
      ;;
    *) echo "unknown: $1" >&2 && exit 64 ;;
  esac
  shift
done

if [ -n "$changed" ]; then
  since=$(git merge-base "$changed" HEAD)
  files=$(git diff --name-only "$since" && git ls-files --others --exclude-standard)
fi
# Whether a file changed whose path matches, or everything is to be checked.
touches() { [ -z "$changed" ] || grep -qE "$1" <<<"$files"; }

engine='^(lib|shaders|hook|assets)/|^pubspec|^dart_test|^analysis_options'
if [ -n "$changed" ] &&
  touches "$engine|^test/.*_gpu_test|^test/support/|^vmap_scene/"; then
  gpu=true
fi

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
step() {
  local name=$1 start=$SECONDS log
  shift
  log="$logs/${name// /_}"
  if "$@" >"$log" 2>&1; then
    echo "ok    $name, $((SECONDS - start)) s"
  else
    echo "FAIL  $name, $((SECONDS - start)) s"
    awk '/^::group::✅/ {passed = 1}
      !passed && !/^✅/ && !/^[0-9:]+ \+[0-9]+( ~[0-9]+)?: /
      /^::endgroup::/ {passed = 0}' "$log" | tail -80
    touch "$logs/failed"
  fi
}
asked() { [ -z "$only" ] || [ "$only" = "$1" ]; }
within() { (cd "$1" && shift && "$@"); }
unit_tests() {
  local files
  files=$(grep -LE "^@Tags\(\['gpu'\]\)" test/*_test.dart |
    tool/part_of_tests.sh "${PART:-1/1}")
  # shellcheck disable=SC2086
  flutter test --exclude-tags gpu \
    -j "$(($(getconf _NPROCESSORS_ONLN) * 3 / 4 + 1))" $files
}
format() {
  dart format --output=none --set-exit-if-changed \
    lib test tool hook bench/lib example/lib example/test \
    example/integration_test demo/lib vmap_flutter_map vmap_scene
}

pids=()
for dir in . vmap_flutter_map vmap_scene vmap_scene/example example bench demo; do
  flutter pub get --directory "$dir" >/dev/null &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done
step "web worker" dart run tool/build_web_worker.dart

if asked unit &&
  touches "$engine|^test/|^android/|^tool/[^/]*\.(dart|tsv|txt)$"; then
  step "unit tests" unit_tests &
fi
asked code && {
  step format format
  step analyze flutter analyze
  for package in vmap_flutter_map vmap_scene example; do
    if touches "$engine|^$package/"; then
      step "tests of $package" within "$package" flutter test
    fi
  done
} &
asked guides && {
  if touches "^lib/|\.md$|^doc/|^tool/(guides/|.*guides)|^vmap_|^pubspec"; then
    step guides dart run tool/check_guides.dart
  fi
  if touches "^lib/|^tool/(fixes/|.*fixes)"; then step "dart fix" dart run tool/check_fixes.dart; fi
  if touches "pubspec|ignore$|^[A-Z]+\.md$|^assets/|^vmap_flutter_map/"; then
    step "publish dry run" dart pub publish --dry-run
    step "adapter's package" tool/adapter_package.sh
  fi
} &
wait
if $gpu; then step "GPU tests" tool/gpu_tests.sh; fi
[ ! -e "$logs/failed" ]
