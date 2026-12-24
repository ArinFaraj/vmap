#!/usr/bin/env bash
# Times the first full picture in Chrome, vmap against MapLibre GL JS: from
# opening the page to the map saying it drew everything, over the fixed views'
# flat Paris, with tiles from the disk cache of tool/fixed_views.sh.
#
#     tool/web_load.sh [out.json] [loads of each, 5 when not given]
#
# WebGL's draw calls are left out, so a machine without a GPU times the maps'
# own work and not its software driver. CHROME names the browser to use.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out=${1:-/tmp/vmap_web_load.json}
port=${PORT:-2911}
"$root/tool/web_compare.sh" --build >"$out.log" 2>&1 || {
  tail -20 "$out.log"
  exit 1
}
python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" /tmp/vmap_web_compare \
  2>>"$out.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done
node "$root/tool/style_compare/web_load.mjs" "http://127.0.0.1:$port" "$out" "${2:-5}"
