#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root/06-documentation"
for f in before-disaster.txt after-restore.txt isolated-restore.txt after-disaster.txt; do
  test -s "$f"
  cmp before-disaster.txt "$f"
  sha256sum "$f"
done
test "$(wc -l < before-disaster.txt)" -eq 5
printf 'PASS: five test rows, all four archived exports byte-identical.
'
