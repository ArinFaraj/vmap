#!/usr/bin/env bash
# Sets vmap beside MapLibre GL JS over the fixed views and writes the table
# in doc/versus-maplibre.md: the first full picture, the work, draws and bytes
# of a moving frame, memory, and MapLibre's render tests. The rows for the
# Flutter package maplibre are copied from tool/versus/flutter_package.json.
#
#     tool/versus.sh <maplibre-gl-js checkout> [out dir] [part ...]
#
# The parts are web, pictures and suite. Without a name web and suite run,
# about 20 minutes on four cores; nothing else should run beside web. The
# table is made of what the out dir holds, so a part can be run again on its
# own. pictures is web with both maps' pictures of each view, which a machine
# without a GPU takes long to draw.
#
# ROUNDS sets how often each time is taken, 5 when not given, ONLY the views
# by name, separated by commas, CHROME the browser, and TABLE another file to
# write. Draws and buffers repeat within about three percent and times within
# about ten. The bytes of labels move with when they are placed, and vmap makes
# one or two more frame buffers in some runs than in others.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
checkout=${1:?usage: tool/versus.sh <maplibre-gl-js checkout> [out dir] [part ...]}
out=${2:-/tmp/vmap_versus}
shift $(($# < 2 ? $# : 2))
if (($# == 0)); then set -- web suite; fi
port=${PORT:-2912}
mkdir -p "$out"

web() {
  "$root/tool/web_compare.sh" --build >"$out/build.log" 2>&1 || {
    tail -20 "$out/build.log"
    exit 1
  }
  cp "$root/tool/versus/page.html" /tmp/vmap_web_compare/versus.html
  python3 "$root/tool/fixed_views/tile_server.py" "$port" \
    "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" /tmp/vmap_web_compare \
    2>"$out/server.log" &
  server=$!
  trap 'kill $server 2>/dev/null || true' EXIT
  until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done
  node "$root/tool/versus/measure.mjs" "http://127.0.0.1:$port" "$out" \
    "${ROUNDS:-5}" "${ONLY:-}" "$@"
}

for part in "$@"; do
  case $part in
    web) web ;;
    pictures) web pictures ;;
    suite) "$root/tool/render_suite.sh" "$checkout" "$out/suite" "" --gpu ;;
    *) echo "no part named $part" >&2 && exit 1 ;;
  esac
done
node "$root/tool/versus/table.mjs" "$out" "${TABLE:-$root/doc/versus-maplibre.md}"
