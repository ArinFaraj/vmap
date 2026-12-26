#!/usr/bin/env bash
# Makes the vmap_flutter_map package as pub.dev takes it and runs the publish
# dry run on it: there it depends on the vmap of this version from pub.dev, not
# on the folder above it. It is made outside the repository, whose .pubignore
# hides it.
#
#     tool/adapter_package.sh [folder]
#
# To publish, once that vmap is on pub.dev: give a folder, remove
# pubspec_overrides.yaml from it and run `dart pub publish` there.
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(sed -n 's/^version: *//p' pubspec.yaml)
if [ $# -gt 0 ]; then
  mkdir "$1"
  out=$(cd "$1" && pwd)
else
  out=$(mktemp -d)
  trap 'rm -rf "$out"' EXIT
fi
git ls-files -z --cached --others --exclude-standard vmap_flutter_map |
  while IFS= read -r -d '' file; do
    to="$out/${file#vmap_flutter_map/}"
    mkdir -p "$(dirname "$to")"
    cp "$file" "$to"
  done
rm -f "$out/pubspec.lock"

awk -v version="$version" '
  /^publish_to:/ { next }
  /^  vmap:$/ { print "  vmap: ^" version; getline; next }
  { print }
' vmap_flutter_map/pubspec.yaml > "$out/pubspec.yaml"
grep -q "^  vmap: ^$version$" "$out/pubspec.yaml"
printf 'dependency_overrides:\n  vmap:\n    path: %s\n' "$PWD" \
  > "$out/pubspec_overrides.yaml"

cd "$out"
dart pub publish --dry-run
