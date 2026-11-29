#!/usr/bin/env bash
# Writes lib/src/gpu/gpu_shim/web/shader_bundle_generated.dart, the reader
# for the shader bundles Flutter's shader compiler writes, from Impeller's
# schema at the Flutter version given (the installed one by default).
#
#     tool/gen_shader_bundle.sh [flutter version]
#
# It needs flatc 24.3.25 on the PATH, or named by FLATC: later versions
# write Dart enums in a shape the web backend does not use.
set -euo pipefail
cd "$(dirname "$0")/.."

flatc=${FLATC:-flatc}
if [ "$("$flatc" --version)" != "flatc version 24.3.25" ]; then
  echo "Needs flatc 24.3.25 (https://github.com/google/flatbuffers/releases/tag/v24.3.25)." >&2
  exit 2
fi
flutter_version=${1:-$(flutter --version --machine | python3 -c 'import json, sys; print(json.load(sys.stdin)["frameworkVersion"])')}
out=lib/src/gpu/gpu_shim/web/shader_bundle_generated.dart
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

curl -fsSL -o "$work/shader_bundle.fbs" \
  "https://raw.githubusercontent.com/flutter/flutter/$flutter_version/engine/src/flutter/impeller/shader_bundle/shader_bundle.fbs"
"$flatc" --dart -o "$work" "$work/shader_bundle.fbs"
{
  sed -n 1p "$work"/*_generated.dart
  cat <<'NOTE'
// ignore_for_file: unused_import, unused_field, unused_element, unused_local_variable, unnecessary_brace_in_string_interps, unnecessary_non_null_assertion, unnecessary_library_name
//
// Written by tool/gen_shader_bundle.sh from Impeller's shader bundle schema,
// with every uint64 field read by fb.Uint32Reader: dart2js and dart2wasm
// have no ByteData.getUint64, and the values fit in 32 bits.
NOTE
  sed -e 1,2d -e 's/fb\.Uint64Reader()/fb.Uint32Reader()/g' "$work"/*_generated.dart
} > "$out"
dart format "$out" >/dev/null
