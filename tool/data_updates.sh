#!/usr/bin/env bash
# Measures what moving many points of the app's own costs, as GeoJSON maps
# and as typed data: the UI thread's time to make the data and to have set it,
# the time until the map shows it, the longest the thread is held meanwhile,
# setting the same again, and memory.
# Medians of 20 updates, each kind in a process of its own.
#
#     tool/data_updates.sh [count ...]
#
# Needs Linux, and xvfb where there is no display.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -gt 0 ] || set -- 1000 10000 50000
(cd "$root/bench" && flutter build linux --profile -t lib/data_updates.dart) \
  >/tmp/vmap_data_updates.log 2>&1 || {
  tail -20 /tmp/vmap_data_updates.log
  exit 1
}
run=("$root"/bench/build/linux/*/profile/bundle/vmap_bench)
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
  run=(xvfb-run -a "${run[@]}")
fi
for count in "$@"; do
  for kind in json typed; do
    KIND=$kind COUNT=$count VMAP_BACKGROUND=1 timeout 60 "${run[@]}" \
      2>&1 | tee -a /tmp/vmap_data_updates.log | grep "^$kind" ||
      echo "$kind $count failed: see /tmp/vmap_data_updates.log"
  done
done
