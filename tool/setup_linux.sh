#!/usr/bin/env bash
# Readies a Debian or Ubuntu machine for every check of this repository, side by
# side: the system's packages, the packages of each folder, the web worker, the
# shaders, and MapLibre's render tests at the version CI takes. What is there
# already is left alone. Needs Flutter, npm and root or sudo.
#
#     tool/setup_linux.sh
set -euo pipefail
cd "$(dirname "$0")/.."

packages=(clang cmake ninja-build pkg-config gcc libgtk-3-dev xvfb xauth libegl1
  libgles2 libgl1-mesa-dri mesa-vulkan-drivers libvulkan-dev
  vulkan-validationlayers)
system() {
  dpkg -s "${packages[@]}" >/dev/null 2>&1 && return
  local as=()
  [ "$(id -u)" = 0 ] || as=(sudo)
  "${as[@]}" apt-get update -qq
  "${as[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    --no-install-recommends "${packages[@]}"
}

version=$(sed -nE 's/^ *ref: [0-9a-f]{40} # (v[0-9.]+)$/\1/p' .github/workflows/render-suite.yml)
maplibre="${XDG_CACHE_HOME:-$HOME/.cache}/ml/maplibre-gl-js-${version#v}"
render_tests() {
  [ -d "$maplibre/node_modules/@mapbox/mvt-fixtures" ] && return
  mkdir -p "$maplibre"
  curl -fsSL "https://codeload.github.com/maplibre/maplibre-gl-js/tar.gz/refs/tags/$version" |
    tar xz -C "$maplibre" --strip-components=1 --wildcards '*/test/integration'
  npm install --prefix "$maplibre" --no-save --ignore-scripts --no-audit \
    --no-fund --silent @mapbox/mvt-fixtures@4.0.0
}

made() {
  local dir
  for dir in . vmap_flutter_map vmap_scene vmap_scene/example example bench demo; do
    flutter pub get --directory "$dir" >/dev/null
  done
  dart run tool/build_web_worker.dart
  flutter test test/shader_bundle_test.dart
}

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
parts=(system render_tests made)
pids=()
for part in "${parts[@]}"; do
  (set -e; "$part") >"$logs/$part" 2>&1 &
  pids+=($!)
done
failed=0
for i in "${!parts[@]}"; do
  if ! wait "${pids[$i]}"; then
    echo "FAIL  ${parts[$i]}" && tail -20 "$logs/${parts[$i]}"
    failed=1
  fi
done
echo "MapLibre's tests: tool/render_suite.sh $maplibre OUT \"\" --gpu"
exit $failed
