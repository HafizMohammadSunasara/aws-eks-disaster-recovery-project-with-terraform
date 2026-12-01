#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
perm="$root/01-permanent-infrastructure"
eks="$root/02-eks-infrastructure"
[[ -f "$perm/backend.tf.bootstrap-original" && -s "$perm/terraform.tfstate" ]] || { echo 'Requires newly bootstrapped local permanent state.' >&2; exit 1; }
: "${1:?Usage: configure-backends.sh MANAGEMENT_PUBLIC_IP/32}"
state=$(terraform -chdir="$perm" output -raw terraform_state_bucket)
backup=$(terraform -chdir="$perm" output -raw kasten_backup_bucket)
python3 - "$root" "$state" "$backup" "$1" <<'PY2'
from pathlib import Path
import ipaddress, sys
root,state,backup,cidr=sys.argv[1:]; root=Path(root)
net=ipaddress.IPv4Network(cidr,strict=True)
assert net.prefixlen==32, 'Use the management host public IPv4 /32'
for f in [root/'01-permanent-infrastructure/backend.tf.bootstrap-original',root/'02-eks-infrastructure/backend.tf',root/'02-eks-infrastructure/main.tf',root/'02-eks-infrastructure/kasten-iam.tf']:
    s=f.read_text().replace('eks-dr-terraform-state-5a7fdd45ca7cb682f21b1ac441',state).replace('eks-dr-kasten-backup-508505d994258f5d521e9297b0',backup)
    target=f.with_name('backend.tf') if f.name.endswith('bootstrap-original') else f
    target.write_text(s)
(root/'02-eks-infrastructure/terraform.tfvars').write_text(f'admin_cidr = "{net}"\n')
PY2
printf 'Backends configured. Migrate permanent state before initializing EKS.
'
