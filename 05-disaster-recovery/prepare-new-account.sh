#!/usr/bin/env bash
set -euo pipefail
src=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
: "${1:?Usage: prepare-new-account.sh /absolute/new/workdir}"
dst=$1
[[ "$dst" = /* && ! -e "$dst" ]] || { echo 'Use a new absolute path, not an existing directory.' >&2; exit 1; }
mkdir -p "$dst/06-documentation"
for dir in 01-permanent-infrastructure 02-eks-infrastructure 03-kasten-configuration 04-test-application 05-disaster-recovery 09-validation; do
  cp -a "$src/$dir" "$dst/"
done
mv "$dst/01-permanent-infrastructure/backend.tf" "$dst/01-permanent-infrastructure/backend.tf.bootstrap-original"
rm -f "$dst/02-eks-infrastructure/terraform.tfvars"
printf 'Prepared %s. Run permanent Terraform locally first; do NOT initialize EKS yet.
' "$dst"
