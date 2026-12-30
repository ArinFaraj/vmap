#!/usr/bin/env bash
# Opens the map in several browsers, scene by scene: the built in style by day
# and by night, flat, tilted, with hills, from above and as a globe, layers of
# an app's own, routes, models, data, controls, gestures, a lost WebGL context, a
# map closed and opened again, and jumps, wheels and swaps after which the first
# picture has to come back. Fails on any error in the console, on a picture far
# from the first browser's, and on a gesture or a tap that does nothing.
#
#     tool/browsers.sh [out dir] [browser,browser] [scene,scene]
#
# The browsers are chrome, firefox, webkit (WebKitGTK, which is not Safari) and
# safari (macOS, after `sudo safaridriver --enable`); chrome,firefox,webkit when
# not given. How each is found is in tool/style_compare/browsers.mjs. Tiles come
# from the disk cache of tool/fixed_views.sh. BUILD=off opens what was built
# before, BUILD=only builds and opens nothing, SEED makes other trouble, and
# CHROME_ARGS goes to Chrome. Takes about eight minutes with a software GPU; PART=2/4 opens the second of four
# parts of the scenes, for as many machines.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out=${1:-/tmp/vmap_browsers_out}
page=/tmp/vmap_browsers
port=${PORT:-2950}
mkdir -p "$out"
if [ "${BUILD:-on}" != off ]; then
  {
    (cd "$root" && dart run tool/build_web_worker.dart)
    (cd "$root/bench" && flutter build web --wasm --no-web-resources-cdn \
      --no-tree-shake-icons -t lib/browsers.dart -o "$page")
  } >"$out/build.log" 2>&1 || {
    tail -20 "$out/build.log"
    exit 1
  }
  cp "$root/vmap_scene/example/assets/car.glb" "$page/"
fi
[ "${BUILD:-on}" != only ] || exit 0
[ -d "$root/tool/style_compare/node_modules" ] ||
  npm install --silent --prefix "$root/tool/style_compare"
python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" "$page" \
  2>"$out/server.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done

run=(node)
if [ "$(uname)" = Linux ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
  run=(xvfb-run -a -s "-screen 0 1400x1000x24" node)
fi
"${run[@]}" "$root/tool/style_compare/browsers.mjs" "http://127.0.0.1:$port" \
  "$out" "${2:-chrome,firefox,webkit}" "${3:-}"
