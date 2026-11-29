#!/usr/bin/env bash
# Prints the notes of a release: the version's section of CHANGELOG.md and
# its page on pub.dev. publish.yml makes each GitHub release from them.
#
#     tool/release_notes.sh 0.31.1
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:?usage: tool/release_notes.sh <version>}
section=$(awk -v heading="## $version" '
  $0 == heading { inside = 1; next }
  /^## / { inside = 0 }
  inside && (NF || started) { started = 1; print }
' CHANGELOG.md)
if [ -z "$section" ]; then
  echo "CHANGELOG.md has no section for $version." >&2
  exit 1
fi
printf '%s\n\nOn pub.dev: https://pub.dev/packages/vmap/versions/%s\n' \
  "$section" "$version"
