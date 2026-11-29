#!/usr/bin/env bash
# Makes the GitHub release of tag vX.Y.Z, with tool/release_notes.sh's notes.
# Only the highest version is marked Latest, so a fix on an older line does
# not take that place, and a version with a suffix is a prerelease.
#
#     tool/release.sh v0.31.1
set -euo pipefail
cd "$(dirname "$0")/.."

tag=${1:?usage: tool/release.sh <tag>}
version=${tag#v}
notes=$(mktemp)
trap 'rm -f "$notes"' EXIT
tool/release_notes.sh "$version" > "$notes"

flags=(--latest=false)
case $version in
  *-*) flags+=(--prerelease) ;;
  *)
    highest=$(git tag -l 'v*' --sort=-v:refname | awk '!/-/ { print; exit }')
    if [ "$highest" = "$tag" ]; then flags=(--latest=true); fi
    ;;
esac
gh release create "$tag" --verify-tag --title "$version" \
  --notes-file "$notes" "${flags[@]}"
