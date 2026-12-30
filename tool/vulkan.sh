#!/usr/bin/env bash
# Plays the crash hunt's app of tool/robust.sh on Vulkan, as Android phones
# draw, with Vulkan's validation layers reading along. Fails on any error they
# report that is not in tool/vulkan/known.tsv, on any error Flutter catches,
# when the app dies, when a thread waits for all the GPU is doing, and when a
# movement waits for a pipeline, which a map at rest is to have made ahead.
# flutter test --enable-impeller draws on Vulkan too, but without the layers.
#
#     tool/vulkan.sh [kind ...]
#
# The kinds are those of tool/robust.sh, and first, which shows every
# view a style has, moves, styles and first when none is given. ROUNDS is how
# many of each but first, HILLS=off and HILLS=on are the two halves of first,
# SYNC=on has the layers follow synchronization too, which no app of Flutter GPU
# can change, and BUILD=off runs what was built before. Needs Linux on x64, gcc and the packages libvulkan-dev,
# vulkan-validationlayers and mesa-vulkan-drivers, whose software driver is taken
# where there is no GPU. The driver says nothing of how fast a phone is or how
# much memory it has.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -gt 0 ] || set -- first moves styles
out=${OUT:-/tmp/vmap_vulkan}
port=${PORT:-2960}
mkdir -p "$out"

engine=$(cat "$(dirname "$(readlink -f "$(command -v flutter)")")/cache/engine.stamp")
held="${XDG_CACHE_HOME:-$HOME/.cache}/vmap_embedder/$engine"
if [ ! -f "$held/libflutter_engine.so" ]; then
  mkdir -p "$held"
  curl -fsSL -o "$held/embedder.zip" \
    "https://storage.googleapis.com/flutter_infra_release/flutter/$engine/linux-x64/linux-x64-embedder.zip"
  unzip -qo "$held/embedder.zip" -d "$held"
fi
gcc -O1 -Wall -I"$held" "$root/tool/vulkan/host.c" -o "$out/host" \
  -L"$held" -lflutter_engine -lvulkan -lpthread -Wl,-rpath,"$held"
if [ "${BUILD:-on}" = on ]; then
  (cd "$root/bench" && flutter build linux --debug -t lib/robust.dart) \
    >"$out/build.log" 2>&1 || {
    tail -20 "$out/build.log"
    exit 1
  }
fi

python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" \
  "$root/vmap_scene/example/assets" 2>"$out/server.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done

shaders="$root/bench/build/linux/x64/debug/bundle/data/flutter_assets/packages/vmap/build/shaderbundles/vmap_vulkan.shaderbundle"
known=$(cut -f1 "$root/tool/vulkan/known.tsv" | grep -v '^#')
try() {
  local kind=$1 port=$2 behind=$3 log="$out/$1.log" status=0 faults new waits late
  local rounds=${ROUNDS:-2}
  local screen="1080 2400 3"
  # Which pipelines are made does not hang on the size of the screen.
  [ "$kind" = first ] && rounds=1 screen="540 1200 1.5"
  python3 "$root/tool/robust/fault_server.py" "$port" "$behind" \
    2>"$out/$kind.server.log" &
  faults=$!
  until curl -s -o /dev/null "http://127.0.0.1:$port/mode/well"; do sleep 0.2; done
  KIND=$kind SERVER="http://127.0.0.1:$port" ROUNDS=$rounds SHADERS=$shaders \
    SYNC="${SYNC:-off}" LIMIT="${LIMIT:-600}" \
    "$out/host" "$root/bench/build/linux/x64/debug/bundle" $screen \
    >"$log" 2>&1 || status=$?
  kill $faults
  new=$(grep '^VULKAN ' "$log" | grep -vE -e "$known" || true)
  waits=$(sed '/^done/,$d' "$log" | grep -c 'waits for the whole GPU' || true)
  if ! grep -q '^HOST .*validation on' "$log" || ! grep -q '(Vulkan)' "$log"; then
    echo "FAIL  $kind: did not draw on Vulkan with its layers on, see $log"
    return 1
  elif [ $status != 0 ] || ! grep -q '^done' "$log"; then
    echo "FAIL  $kind: ended with $status, in full in $log"
    grep -A12 '^FAULT' "$log" | head -60 || true
    tail -5 "$log"
    return 1
  elif [ -n "$new" ]; then
    echo "FAIL  $kind: Vulkan's layers report, in full in $log"
    echo "$new"
    return 1
  fi
  # Impeller does so to read a decoded image, for one: see imagePixels.
  if [ "$waits" != 0 ]; then
    echo "FAIL  $kind: waited $waits times for the whole GPU, see $log"
    return 1
  fi
  late=$(awk '/^SCENE/ { scene = $0; moves = !/open/ }
    /^PIPELINE/ { made++; if (moves) print scene ": " $0 }
    END { if (!made) print "none was made at all" }' "$log")
  if [ "$kind" = first ] && [ -n "$late" ]; then
    echo "FAIL  $kind: movements waited for pipelines, see $log"
    echo "$late"
    return 1
  fi
  echo "ok    $kind"
}

failed=0
tries=()
at=$port
for kind in "$@"; do
  while [ "$(jobs -rp | wc -l)" -gt "${JOBS:-2}" ]; do sleep 0.5; done
  at=$((at + 1))
  try "$kind" "$at" "$port" &
  tries+=($!)
done
for t in "${tries[@]}"; do wait "$t" || failed=1; done
exit $failed
