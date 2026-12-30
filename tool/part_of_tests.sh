#!/usr/bin/env bash
# Deals test files out to several machines: prints those of its input that are
# part 2 of 6, when told 2/6. Every file is in one part, and the parts take about
# as long by tool/test_seconds.tsv, where a file not named takes a second or two.
#
#     ls test/*_test.dart | tool/part_of_tests.sh 2/6
set -euo pipefail
awk -F'\t' 'NR == FNR { took[$1] = $2; next }
  { print ($1 in took ? took[$1] : 1.5) "\t" $1 }' \
  "$(dirname "$0")/test_seconds.tsv" - |
  sort -k1,1nr -k2 |
  awk -F'\t' -v part="${1%/*}" -v parts="${1#*/}" '{
    least = 1
    for (i = 2; i <= parts; i++) if (sum[i] + 0 < sum[least] + 0) least = i
    sum[least] += $1
    if (least == part) print $2
  }'
