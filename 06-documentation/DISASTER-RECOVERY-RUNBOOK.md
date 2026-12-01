# Disaster recovery runbook

**DANGER — destructive test. Dedicated disposable account only.** Never run against production. Original execution destroyed the Terraform-managed EKS stack, not the permanent bucket stack. A reviewed saved plan and an explicit operator decision are required; no automated destroy/apply is provided.

## Gate 1 — prove recovery is possible

- Confirm AWS identity, current context and that `02-eks-infrastructure` contains only the intended lab stack. Confirm management host is outside that VPC.
- Permanent Terraform state and backup buckets exist, versioning and private access are enabled; test read access and record object count/size.
- Application restore point is exported with data; Kasten DR catalog backup is exported and includes that point. Secure original cluster ID and passphrase separately.
- Isolated restore passed, original baseline file is nonempty and hash recorded. Record VPC and endpoint, nodes, PVCs, EBS volumes/snapshots and dependencies.
- Ensure the EKS destroy plan does not contain S3 bucket deletion or unrelated resources. If the plan is wrong or backup not proven, stop.

## Phase 1 — record and destroy

Execute from the replay working directory. Record UTC drill start, create a saved destroy plan for the EKS stack only, and review the full plan. The helper only creates and displays the plan.

```bash
date -u +%Y-%m-%dT%H:%M:%SZ > 06-documentation/disaster-start.txt
bash 05-disaster-recovery/plan-destroy.sh
```

Only after all gates pass, manually execute the following one command:

```bash
terraform -chdir=02-eks-infrastructure apply eks-destroy.tfplan
```

Verify the Terraform state is empty, the original cluster and VPC are absent, and both permanent S3 buckets still exist. Do not delete any remaining EBS resources indiscriminately. In the actual exercise Terraform reported 61 destroyed, the cluster disappeared, and the original backup listing still contained 287 objects, 29.0 MiB. Old EBS artifacts were not independently purged.

## Phase 2 — reconstruct the platform

```bash
terraform -chdir=02-eks-infrastructure plan -out=eks-recovery.tfplan
terraform -chdir=02-eks-infrastructure show eks-recovery.tfplan
terraform -chdir=02-eks-infrastructure apply eks-recovery.tfplan
aws eks update-kubeconfig --region us-east-1 --name eks-dr-cluster
kubectl get nodes -o wide
kubectl get pods -A
```

Record new VPC, subnets, endpoint and worker identities; cluster name is reused but the infrastructure is new. Wait for system readiness. Repeat storage/Kasten steps 4 in the implementation guide (including service account annotation using the **new** role ARN). Do not create or seed the PostgreSQL workload. Create temporary dashboard access and reconnect the SSH tunnel as before.

## Phase 3 — restore Kasten catalog

1. Recreate the `aws-s3-backup` location profile pointing at the surviving backup bucket, validate.
2. In Settings, choose Restore Kasten, select that location profile, enter the original cluster ID and same DR passphrase.
3. Choose a usable **Exported Catalog Snapshot** that includes the application point. The actual exercise selected the Dec 2 ~02:03 IST exported catalog snapshot. Do not pick the option labelled No Catalog Snapshot merely because it has the same time.
4. Confirm and wait for the Disaster Recovery Completed dialog. Reopen dashboard, verify the old policies and application restore points returned. Record the ownership message; defer the ownership ConfigMap deletion until you validate the application and confirm the original instance is gone.

## Phase 4 — restore the application

1. In Restore Points select `dr-demo` and an exported point with data.
2. Choose Restore; explicitly set target namespace `dr-demo` (create if needed) and select all necessary application resources. Do not accept `default` by accident. The original exercise did initially restore into default, then restored correctly into dr-demo; retain that evidence.
3. Wait for Restore Completed; check StatefulSet, service, pod and bound PVC in `dr-demo`. Use the recovered Secret, not newly seeded data.
4. Export the database to `after-disaster.txt` and compare with the original baseline using the commands in ALL-COMMANDS.

## Phase 5 — cutover and fresh backup

Only when the old Kasten instance is permanently gone and no other instance owns the same backup data, review the Kasten recovery dialog and delete `k10-dr-remove-to-get-ownership` in `kasten-io`. This enables background maintenance ownership. Do not delete if running a temporary/parallel recovery. Verify policies, nodes and workload health. Run `postgres-dr-backup` once and verify both backup and export complete. The original run ended with successful application backup/export. A subsequent fresh catalog backup and cleanup are recommended handover tasks, not recorded successes.

## Stop conditions and escalation

- No exported point: stop; do not destroy anything.
- DR passphrase unavailable: recover from authorized secret custody; do not guess or reset it expecting old data to decrypt.
- Wrong namespace: restore to intended namespace and validate before cleaning the duplicate.
- Hash mismatch: preserve both exports, compare ordered SQL output and inspect restore point; do not reseed or claim success.
- Terraform plan unexpected: stop and inspect account, backend, state, module versions and dependency changes.

Official recovery reference: https://docs.kasten.io/latest/operating/dr/
