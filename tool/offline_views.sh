#!/usr/bin/env bash
# Draws a few of the fixed views from a server, downloads a region around
# each, stops the server, and draws them again in a new process from the
# regions alone. Fails when a picture is not the same, or when the map closer
# than its region shows no tiles.
#
#     tool/offline_views.sh [out dir] [view,view]
#
# Needs what tool/fixed_views.sh needs, and shares its cache of tiles. Takes
# about a minute and a half with a software GPU.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out=${1:-/tmp/vmap_offline_views}
only=${2:-paris-flat,erbil,zermatt}
port=${PORT:-2914}
mkdir -p "$out"
out="$(cd "$out" && pwd)"
mkdir -p "$out/online" "$out/offline"
rm -f "$out"/online/*.png "$out"/offline/*.png
[ -e "$out/kept" ] && rm -r "$out/kept"

case "$(uname -s)" in
  Linux) platform=linux ;;
  *) platform=macos ;;
esac
(cd "$root/bench" && flutter pub get && flutter build "$platform" --profile \
  -t lib/offline_views.dart) >"$out/build.log" 2>&1 || {
  tail -20 "$out/build.log"
  exit 1
}
if [ "$platform" = linux ]; then
  run=("$root"/bench/build/linux/*/profile/bundle/vmap_bench)
  if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    run=(xvfb-run -a "${run[@]}")
  fi
else
  bundle=$(ls -d "$root"/bench/build/macos/Build/Products/Profile/*.app | head -1)
  run=("$bundle/Contents/MacOS/$(basename "$bundle" .app)")
fi

phase() {
  PHASE=$1 OUT="$out" ONLY="$only" SERVER="http://127.0.0.1:$port" \
    VIEWS="$root/tool/fixed_views/views.json" VMAP_BACKGROUND=1 \
    "${run[@]}" >"$out/$1.log" 2>&1 || {
    tail -20 "$out/$1.log"
    exit 1
  }
  cat "$out/$1.txt"
}

python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" 2>"$out/server.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done
phase online
phase download
kill $server
wait $server 2>/dev/null || true
phase offline
