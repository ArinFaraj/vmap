#!/usr/bin/env bash
# Tries to break the map in an app on Linux: flights cut short, jumps anywhere,
# fingers all over it, styles, hills and data swapped, maps opened and closed,
# odd sizes, the app sent to the background, and tiles that fail, are empty,
# damaged or never come. Fails when the app dies, on any error Flutter catches,
# when the memory held at one and the same view goes on growing, and when a map
# shows another picture than one made afresh for the same view.
#
#     tool/robust.sh [kind ...]
#
# The kinds: moves jumps fingers styles pages sizes sleep tiles, and with what an
# app puts on the map: layers words asks shared offline mixed. ROUNDS and SEED
# choose how long and which way, GROWTH how many MB the second half of the
# rounds may add, JOBS how many kinds run at once. COMPARE=off leaves the
# pictures out. BUILD=off runs what was built before. Needs xvfb where there is
# no display. Tiles come from the disk cache of tool/fixed_views.sh.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -gt 0 ] || set -- moves jumps fingers styles pages sizes sleep tiles \
  layers words asks shared offline mixed
out=${OUT:-/tmp/vmap_robust}
port=${PORT:-2940}
mkdir -p "$out"
if [ "${BUILD:-on}" = on ]; then
  (cd "$root/bench" && flutter build linux --profile -t lib/robust.dart) \
    >"$out/build.log" 2>&1 || {
    tail -20 "$out/build.log"
    exit 1
  }
fi
python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" 2>"$out/server.log" &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$port/"; do sleep 0.2; done

run=("$root"/bench/build/linux/*/profile/bundle/vmap_bench)
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
  run=(xvfb-run -a -s "-screen 0 1400x1000x24" "${run[@]}")
fi

try() {
  local kind=$1 port=$2 behind=$3 log="$out/$1.log" status=0 held faults
  python3 "$root/tool/robust/fault_server.py" "$port" "$behind" \
    2>"$out/$kind.server.log" &
  faults=$!
  until curl -s -o /dev/null "http://127.0.0.1:$port/mode/well"; do sleep 0.2; done
  # Large blocks go straight back to the system, so that what is freed counts.
  mkdir -p "$out/$kind"
  rm -f "$out/$kind"/*.png
  KIND=$kind SERVER="http://127.0.0.1:$port" PICTURES="$out/$kind" \
    CAR="$root/vmap_scene/example/assets/car.glb" MALLOC_MMAP_THRESHOLD_=262144 \
    timeout "${LIMIT:-900}" "${run[@]}" >"$log" 2>&1 || status=$?
  kill $faults
  held=$(awk '/^memory_mb/ {print $7 - $5}' "$log")
  if [ $status != 0 ] || ! grep -q '^done' "$log"; then
    echo "FAIL  $kind: ended with $status, see $log"
    return 1
  elif [ "${held:-0}" -gt "${GROWTH:-60}" ]; then
    echo "FAIL  $kind: holds $held MB more after the second half of its rounds"
    return 1
  fi
  echo "ok    $kind: $(grep '^memory_mb' "$log")"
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
