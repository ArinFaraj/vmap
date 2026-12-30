#!/usr/bin/env bash
# Adds up what tool/render_suite.sh printed on each machine that had a part, and
# fails when fewer of MapLibre's tests pass than tool/render_suite_floor.txt.
#
#     tool/render_suite_floor.sh <output> ...
set -euo pipefail
floor=$(cat "$(dirname "$0")/render_suite_floor.txt")
say=
[ -z "${GITHUB_ACTIONS:-}" ] || say=::notice::
cat "$@" | awk -v files=$# -v floor="$floor" -v say="$say" '
  { sub(/^flutter: /, "") }
  /^render suite:/ { passed += $3; all += $5 }
  /^must pass:/ { must += $3; of += $5; parts++ }
  /^must pass but failed:/ { sub(/^must pass but failed: /, ""); failed = failed " " $0 }
  END {
    print say "render suite: " passed " of " all " passed"
    print say "must pass: " must " of " of " passed, floor " floor
    if (failed) print say "must pass but failed:" failed
    if (parts != files) { print "only " parts " of " files " parts have a score"; exit 1 }
    exit must < floor
  }'
