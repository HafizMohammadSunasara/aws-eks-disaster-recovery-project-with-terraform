#!/usr/bin/env bash
set -euo pipefail
: "${1:?Usage: verify-live.sh /path/to/baseline.txt [namespace]}"
baseline=$1; ns=${2:-dr-demo}
test -s "$baseline"
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
kubectl exec -n "$ns" postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb -At -c 'SELECT * FROM customers ORDER BY id;' > "$tmp"
test -s "$tmp"
sha256sum "$baseline" "$tmp"
cmp "$baseline" "$tmp"
echo 'PASS: selected customer rows match baseline.'
