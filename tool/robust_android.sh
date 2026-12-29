#!/usr/bin/env bash
# Plays the crash hunt's app of tool/robust.sh on a running Android emulator or
# a phone. An emulator draws with OpenGL ES, a phone mostly with Vulkan. Fails
# when the app dies, on any error Flutter catches, and when a map shows another
# picture than one made afresh.
#
#     tool/robust_android.sh <device> [kind ...]
#
# The kinds are those of tool/robust.sh, moves and mixed when none is given;
# ROUNDS and SEED as there. The tiles come from this machine, over adb.
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
device=${1:?usage: tool/robust_android.sh <device> [kind ...]}
shift
[ $# -gt 0 ] || set -- moves mixed
out=${OUT:-/tmp/vmap_robust_android}
port=${PORT:-2970}
app=dev.vmap.bench
mkdir -p "$out"

python3 "$root/tool/fixed_views/tile_server.py" "$port" \
  "${VMAP_TILE_CACHE:-$HOME/.cache/vmap_fixed_views}" \
  "$root/vmap_scene/example/assets" 2>"$out/server.log" &
server=$!
python3 "$root/tool/robust/fault_server.py" $((port + 1)) "$port" \
  2>"$out/faults.log" &
faults=$!
trap 'kill $server $faults 2>/dev/null || true' EXIT

on() { timeout 60 adb -s "$device" "$@"; }

play() {
  local kind=$1 log="$out/$1.log" abi until reads
  abi=$(on shell getprop ro.product.cpu.abi | tr -d '\r')
  (cd "$root/bench" && flutter build apk --profile -t lib/robust.dart \
    --target-platform "$([ "$abi" = x86_64 ] && echo android-x64 || echo android-arm64)" \
    --dart-define=KIND="$kind" --dart-define=ROUNDS="${ROUNDS:-4}" \
    --dart-define=SEED="${SEED:-1}" \
    --dart-define=SERVER="http://127.0.0.1:$((port + 1))") \
    >"$out/build.log" 2>&1 || {
    tail -20 "$out/build.log"
    return 1
  }
  on uninstall "$app" >/dev/null 2>&1
  timeout 300 adb -s "$device" install -r -g \
    "$root/bench/build/app/outputs/flutter-apk/app-profile.apk" >/dev/null || return 1
  on reverse "tcp:$((port + 1))" "tcp:$((port + 1))" >/dev/null
  curl -s -o /dev/null "http://127.0.0.1:$((port + 1))/mode/well"
  on logcat -c
  adb -s "$device" logcat -v raw -s flutter:V AndroidRuntime:E DEBUG:F libc:F \
    >"$log" 2>/dev/null &
  reads=$!
  on shell am start -W -n "$app/.MainActivity" >/dev/null
  until=$((SECONDS + ${LIMIT:-900}))
  while [ $SECONDS -lt $until ]; do
    sleep 5
    grep -q '^done' "$log" && break
    [ -n "$(on shell pidof "$app" 2>/dev/null)" ] || break
  done
  kill $reads
  grep -E '^(round|  after|FAULT|told|memory_mb|done)' "$log"
  if ! grep -q '^done' "$log"; then
    echo "FAIL  $kind: no end, see $log"
    tail -40 "$log"
    on shell true || echo "The device is gone."
    return 1
  elif ! grep -q '^done faults 0' "$log"; then
    echo "FAIL  $kind: see $log"
    grep -A12 '^FAULT' "$log" | head -60
    return 1
  fi
  echo "ok    $kind"
}

failed=0
for kind in "$@"; do play "$kind" || failed=1; done
exit $failed
