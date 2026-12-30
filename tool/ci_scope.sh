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

# Runs of pull requests tested a merge, not the commit they name, and quick
# runs left jobs out.
week=$(python3 -c 'import datetime as d
print((d.datetime.now(d.timezone.utc) - d.timedelta(days=7)).strftime("%Y-%m-%d"))')
passed=$(gh api -X GET \
  "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs" \
  -f status=success -f per_page=50 -f created=">=$week" --jq '
  .workflow_runs[] | select(.event == "push" or .event == "workflow_dispatch")
  | select(.head_repository.full_name == .repository.full_name)
  | select(.display_title | startswith("Quick checks of ") | not)
  | "\(.head_sha) \(.head_commit.tree_id)"') || { echo all && exit; }

if grep -q " $(git rev-parse 'HEAD^{tree}')$" <<<"$passed"; then
  echo none && exit
fi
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
