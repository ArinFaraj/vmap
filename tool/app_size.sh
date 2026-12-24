#!/usr/bin/env bash
# What vmap adds to a Linux app: a release build of an app with a map against
# one without, each compressed and without Flutter's engine.
#
#     tool/app_size.sh [out.json]
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out=${1:-/tmp/vmap_app_size.json}
work=/tmp/vmap_app_size

build() {
  local app="$work/$1"
  [ -d "$app" ] || flutter create --platforms=linux --project-name "$1" "$app"
  cat >"$app/lib/main.dart"
  shift
  (cd "$app" && { (($# == 0)) || flutter pub add "$@"; } && flutter build linux --release)
}
size() {
  tar -C "$work/$1"/build/linux/*/release/bundle --sort=name \
    --exclude=libflutter_linux_gtk.so --exclude=icudtl.dat -cf - . | gzip -9 | wc -c
}

mkdir -p "$work"
{
  build without_map <<'DART'
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: Scaffold(body: Text('no map'))));
DART
  build with_map "vmap:{path: $root}" <<'DART'
import 'package:flutter/material.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(
  const MaterialApp(
    home: Scaffold(
      body: Vmap(
        initialCamera: VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
      ),
    ),
  ),
);
DART
} >"$out.log" 2>&1 || {
  tail -20 "$out.log"
  exit 1
}
with=$(size with_map)
without=$(size without_map)
echo "{\"with\": $with, \"without\": $without}" >"$out"
echo "vmap adds $(((with - without) / 1000)) KB compressed to a Linux app"
