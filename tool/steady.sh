#!/usr/bin/env bash
# Plays a tilt back to flat ground, a dive into a city, a slow turn over a city
# at night and a flight out to the globe and back in Chrome, frame by frame.
# Fails when much of the picture changes between two frames, when windows and
# walls swap or sparkle, when a frame is nearly all one colour, or when
# Flutter's buttons over the map are missing from one. Fails too when a shader is
# first compiled in mid move, which on a device holds one frame up, and on any
# error of the page, in its console or that the map reports.
#
#     tool/steady.sh [out dir] [move,move]
#
# The moves and the limits are in tool/style_compare/steady.json. The two
# pictures around every fault are kept in the out dir. Tiles come from the disk
# cache of tool/fixed_views.sh. CHROME names the browser to use. Takes about
# five minutes with a software GPU.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out=${1:-/tmp/vmap_steady}
port=${PORT:-2912}
mkdir -p "$out"
"$root/tool/web_compare.sh" --build >"$out/build.log" 2>&1 || {
  tail -20 "$out/build.log"
  exit 1
}
python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" /tmp/vmap_web_compare \
  2>"$out/server.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done
rm -f "$out"/*.png
node "$root/tool/style_compare/steady.mjs" "http://127.0.0.1:$port" "$out" "${2:-}"
