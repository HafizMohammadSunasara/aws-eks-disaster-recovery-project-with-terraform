#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root/02-eks-infrastructure"
aws sts get-caller-identity
terraform state list
printf 'Only the EKS stack may be destroyed. Verify exported application and catalog backups, secure passphrase, and isolated restore before proceeding.
'
read -r -p 'Type PLAN-EKS-ONLY to create a destroy PLAN (no apply): ' confirm
[[ "$confirm" == PLAN-EKS-ONLY ]] || exit 1
terraform plan -destroy -out=eks-destroy.tfplan
terraform show -no-color eks-destroy.tfplan
