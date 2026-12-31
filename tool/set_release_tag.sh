#!/usr/bin/env bash
# Sets the tag of version X.Y.Z on a commit of main and starts publish.yml on
# it, whose last step waits for the approval of the pub.dev environment. Run by
# release.yml, or with --check, which only looks. Fails unless the commit is
# main's newest, holds that version with its changelog entry, has no tag of it
# yet, and passed every workflow a release waits for.
#
#     tool/set_release_tag.sh X.Y.Z [--check]
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:?usage: tool/set_release_tag.sh <version> [--check]}
repo=${GITHUB_REPOSITORY:-ArinFaraj/vmap}
tag=v$version
sha=$(git rev-parse HEAD)
fail() {
  echo "$*" >&2
  exit 1
}

[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] ||
  fail "$version is not a version"
[ "$(gh api "repos/$repo/git/ref/heads/main" --jq .object.sha)" = "$sha" ] ||
  fail "$sha is not the newest commit of main"
grep -qxF "version: $version" pubspec.yaml || fail "pubspec.yaml has no $version"
tool/release_notes.sh "$version" >/dev/null
tags=$(gh api "repos/$repo/git/matching-refs/tags/$tag" --jq '.[].ref')
if grep -qxF "refs/tags/$tag" <<<"$tags"; then fail "$tag is there already"; fi

for workflow in ci.yml render-suite.yml devices.yml; do
  last=$(gh api "repos/$repo/actions/workflows/$workflow/runs?head_sha=$sha&branch=main&per_page=1" \
    --jq '.workflow_runs[0] | "\(.status) \(.conclusion)"')
  [ "$last" = "completed success" ] || fail "$workflow on $sha: $last"
done
echo "$sha is ready to be $version"
[ "${2:-}" != --check ] || exit 0

gh api "repos/$repo/git/refs" -f "ref=refs/tags/$tag" -f "sha=$sha" --jq .ref
# A tag set with a workflow's own token starts no workflow, a dispatch does.
gh api "repos/$repo/actions/workflows/publish.yml/dispatches" -f "ref=$tag"
