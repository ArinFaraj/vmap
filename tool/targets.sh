#!/usr/bin/env bash
# Measures the table of target numbers in doc/design/overhaul/plan.md: the
# fixed views, the render suite, the first picture on the web and the size of
# an app. About half an hour on four cores; nothing else should run beside it.
#
#     tool/targets.sh <maplibre-gl-js checkout> [out dir] [part ...]
#
# The parts are views, suite, web and size, all of them when none is named.
# The table is made of what the out dir holds, so a part can be run again on
# its own. The numbers of a phone come from tool/bench_device.sh.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
checkout=${1:?usage: tool/targets.sh <maplibre-gl-js checkout> [out dir] [part ...]}
out=${2:-/tmp/vmap_targets}
shift $(($# < 2 ? $# : 2))
if (($# == 0)); then set -- size web suite views; fi
mkdir -p "$out"
for part in "$@"; do
  case $part in
    views) "$root/tool/fixed_views.sh" "$out/views" ;;
    suite) "$root/tool/render_suite.sh" "$checkout" "$out/suite" "" --gpu ;;
    web) "$root/tool/web_load.sh" "$out/web.json" ;;
    size) "$root/tool/app_size.sh" "$out/size.json" ;;
    *) echo "no part named $part" >&2 && exit 1 ;;
  esac
done
dart run "$root/tool/targets.dart" "$out"
