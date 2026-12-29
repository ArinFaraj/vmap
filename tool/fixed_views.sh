#!/usr/bin/env bash
# Draws the fixed views with vmap, offscreen, on macOS or Linux: a picture of
# each, and what a frame of each costs in draws, binds, bytes and Dart time.
#
#     tool/fixed_views.sh [out dir] [--only name,name] [--vmap checkout]
#                         [--against earlier out dir] [--pictures] [--moving]
#
# --vmap measures another checkout of vmap with this one's tool, for numbers
# from before a change. --against sets the numbers beside those of an earlier
# run and says how many pixels of each picture changed. --pictures skips the
# measuring. --moving lays a route and THINGS moving things, 1000 when not
# set, over each. The views are in tool/fixed_views/views.json; --only takes the
# starts of their names.
#
# Tiles are fetched once into VMAP_TILE_CACHE, ~/.cache/vmap_fixed_views when
# not set, so two runs draw the same map. Counts and bytes repeat within
# half a percent, the Dart heap within about five; times only compare builds measured
# on one machine with nothing else running. All the views take about 15
# minutes with a software GPU.
#
# Linux needs what `flutter build linux` needs, and with no display, Xvfb.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out=/tmp/vmap_fixed_views/out
vmap=$root
only=
against=
pictures=false
main=fixed_views
while (($#)); do
  case $1 in
    --only) only=$2 && shift ;;
    --vmap) vmap="$(cd "$2" && pwd)" && shift ;;
    --against) against="$(cd "$2" && pwd)" && shift ;;
    --pictures) pictures=true ;;
    --moving) main=moving_views ;;
    --*) sed -n '2,/^set/p' "$0" | sed '$d' && exit 1 ;;
    *) out=$1 ;;
  esac
  shift
done
mkdir -p "$out"
out="$(cd "$out" && pwd)"
port=${PORT:-2910}
cache=${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}
app=/tmp/vmap_fixed_views/app$(echo "$vmap" | tr / _)

# The bench is built from a copy, whose flutter_gpu counts its calls.
flutter_root="$(flutter --version --machine 2>/dev/null |
  sed -nE 's/.*"flutterRoot": "([^"]*)".*/\1/p')"
mkdir -p "$app"
tar -C "$root/bench" --exclude=./build --exclude=./.dart_tool \
  --exclude=ephemeral -cf - . | tar -C "$app" -xf -
sed -i.bak "s#path: \.\.\$#path: $vmap#; s#path: \.\./#path: $vmap/#" \
  "$app/pubspec.yaml"
printf 'dependency_overrides:\n  flutter_gpu:\n    path: flutter_gpu\n' \
  >"$app/pubspec_overrides.yaml"
dart run "$root/tool/fixed_views/count_gpu.dart" "$flutter_root" "$app/flutter_gpu"
echo "export 'package:flutter_gpu/gpu.dart' show gpuCounts, gpuHeld;" \
  >"$app/lib/gpu_counts.dart"

case "$(uname -s)" in
  Linux) platform=linux ;;
  *) platform=macos ;;
esac
(cd "$app" && flutter pub get && flutter build "$platform" --profile \
  -t lib/$main.dart) >"$out/build.log" 2>&1 || {
  tail -20 "$out/build.log"
  exit 1
}
if [ "$platform" = linux ]; then
  run=("$app"/build/linux/*/profile/bundle/vmap_bench)
  if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    run=(xvfb-run -a "${run[@]}")
  fi
else
  bundle=$(ls -d "$app"/build/macos/Build/Products/Profile/*.app | head -1)
  run=("$bundle/Contents/MacOS/$(basename "$bundle" .app)")
fi

python3 "$root/tool/fixed_views/tile_server.py" "$port" "$cache" \
  2>"$out/server.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done

rm -f "${out:?}"/*.png "${out:?}/results.json"
VMAP_BACKGROUND=1 OUT="$out" VIEWS="${VIEWS:-$root/tool/fixed_views/views.json}" \
  ONLY="$only" PICTURES_ONLY="$pictures" SERVER="http://127.0.0.1:$port" \
  "${run[@]}" >"$out/run.log" 2>&1 || {
  tail -20 "$out/run.log"
  exit 1
}
dart run "$root/tool/fixed_views/report.dart" "$out" ${against:+"$against"}
