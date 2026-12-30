#!/usr/bin/env bash
# Fetches MapLibre GL JS's render tests at the version CI takes, with the vector
# tiles some of them read, and prints the folder they are in. What is there
# already is left alone. Needs npm.
#
#     tool/render_suite.sh "$(tool/maplibre_tests.sh)" OUT "" --gpu
set -euo pipefail
version=6.23.1
commit=4598385389ccba024dff049ff39e7925ae555e29
dir="${XDG_CACHE_HOME:-$HOME/.cache}/ml/maplibre-gl-js-$version"
if [ ! -d "$dir/node_modules/@mapbox/mvt-fixtures" ]; then
  mkdir -p "$dir"
  pattern=(--wildcards)
  [ "$(uname -s)" = Linux ] || pattern=()
  curl -fsSL "https://codeload.github.com/maplibre/maplibre-gl-js/tar.gz/$commit" |
    tar xz -C "$dir" --strip-components=1 ${pattern[@]+"${pattern[@]}"} '*/test/integration'
  npm install --prefix "$dir" --no-save --ignore-scripts --no-audit \
    --no-fund --silent @mapbox/mvt-fixtures@4.0.0 >&2
fi
echo "$dir"
