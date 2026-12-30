#!/usr/bin/env bash
# Builds the page vmap's public demo is, with the comparison beside it, as
# GitHub Pages serves it. The two builds go side by side.
#
#     tool/build_demo.sh <out dir> [page|compare]    one of them, or both
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$(cd "$1" && pwd)
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT

web=(flutter build web --wasm --release --no-web-resources-cdn --pwa-strategy=none)
page() {
  cd demo
  flutter pub get
  "${web[@]}" --base-href /vmap/ -o "$logs/page"
}
compare() {
  cd bench
  flutter pub get
  "${web[@]}" --no-tree-shake-icons --base-href /vmap/compare/ \
    -t lib/compare_web.dart -o "$logs/compare"
}
maplibre() {
  cd tool/style_compare
  npm install --ignore-scripts --no-audit --no-fund
}
dart run tool/build_web_worker.dart
case ${2:-} in
  '') parts=(page compare maplibre) ;;
  compare) parts=(compare maplibre) ;;
  *) parts=("$2") ;;
esac
pids=()
for part in "${parts[@]}"; do
  (set -e; "$part") >"$logs/$part.log" 2>&1 &
  pids+=($!)
done
failed=0
for i in "${!parts[@]}"; do
  if ! wait "${pids[$i]}"; then
    echo "FAIL  ${parts[$i]}" && tail -40 "$logs/${parts[$i]}.log"
    failed=1
  fi
done
[ $failed = 0 ]

[ ! -d "$logs/page" ] || cp -R "$logs/page/." "$out/"
[ -d "$logs/compare" ] || exit 0
mkdir -p "$out/compare/dist"
cp -R "$logs/compare/." "$out/compare/"
from=tool/style_compare/node_modules
cp "$from"/maplibre-gl/dist/maplibre-gl{,-worker}.mjs \
  "$from/maplibre-gl/dist/maplibre-gl.css" "$out/compare/dist/"
cp "$from/@mapbox/mapbox-gl-rtl-text/dist/mapbox-gl-rtl-text.js" "$out/compare/rtl.js"
