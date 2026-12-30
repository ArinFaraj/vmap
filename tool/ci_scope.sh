#!/usr/bin/env bash
# Says which of a workflow's jobs a commit needs, by what changed since a commit
# that passed them all in the last week: nothing when its files are the same,
# as after a merge that takes over a tested branch.
#
#     tool/ci_scope.sh <workflow file>    needs GH_TOKEN and GITHUB_REPOSITORY
#
# Prints one word: none, docs, tests or all. A tag, a commit nothing is known
# of and any trouble in finding out give all.
set -uo pipefail
workflow=$1
if [[ "${GITHUB_REF:-}" == refs/tags/* ]]; then echo all && exit; fi

# What needs no more than the check job, and what draws no other map.
docs='^(doc/|vmap_scene/doc/|[^/]*\.md$|vmap_scene/[^/]*\.md$|vmap_flutter_map/[^/]*\.md$|LICENSE$|NOTICES$|demo/|\.github/workflows/demo\.yml$)'
tests='^(test/|vmap_scene/test/|vmap_flutter_map/test/)'
if [ "$workflow" = render-suite.yml ]; then
  docs="$docs|$tests|^(example|demo|vmap_flutter_map|vmap_scene|android)/"
fi

# Quick runs left jobs out. Runs of pull requests tested a merge, not the commit
# they name: the two are the same where that commit held all of main.
week=$(python3 -c 'import datetime as d
print((d.datetime.now(d.timezone.utc) - d.timedelta(days=7)).strftime("%Y-%m-%d"))')
passed=$(gh api -X GET \
  "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs" \
  -f status=success -f per_page=50 -f created=">=$week" --jq '
  .workflow_runs[]
  | select(.event as $e | ["push", "workflow_dispatch", "pull_request"] | index($e))
  | select(.head_repository.full_name == .repository.full_name)
  | select(.display_title | startswith("Quick checks of ") | not)
  | "\(.head_sha) \(.head_commit.tree_id) \(.event)"') || { echo all && exit; }

tree=$(git rev-parse 'HEAD^{tree}')
if grep -qE " $tree (push|workflow_dispatch)$" <<<"$passed"; then
  echo none && exit
fi
before=$(git cat-file -p HEAD | sed -n 's/^parent //p;/^$/q' | head -1)
while read -r commit _; do
  [ -n "$commit" ] && [ -n "$before" ] || continue
  behind=$(gh api "repos/$GITHUB_REPOSITORY/compare/$before...$commit?per_page=1" \
    --jq .behind_by) || continue
  if [ "$behind" = 0 ]; then echo none && exit; fi
done < <(grep " $tree pull_request$" <<<"$passed")
passed=$(grep -v ' pull_request$' <<<"$passed")
best=all
while read -r commit _; do
  [ -n "$commit" ] || continue
  git cat-file -e "$commit^{commit}" 2>/dev/null ||
    git fetch -q --depth 1 origin "$commit" 2>/dev/null || continue
  files=$(git diff --name-only "$commit" HEAD) || continue
  if ! grep -qvE "$docs" <<<"$files"; then echo docs && exit; fi
  if ! grep -qvE "$docs|$tests" <<<"$files"; then best=tests; fi
done <<<"$(head -10 <<<"$passed")"
echo "$best"
