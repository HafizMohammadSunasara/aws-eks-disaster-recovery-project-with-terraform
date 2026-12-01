# Handover and operations

## Information to transfer securely

Account/region, state and backup bucket names, state keys, cluster name and access role, original cluster ID, Kasten chart version, location profile, policy schedule, recovery passphrase and ownership state. Transfer credentials/passphrase through a password manager or approved vault, never Git. Record who owns the backup account and can approve destructive tests.

## Daily / periodic checks

Check node health, pod readiness, storage capacity, location profile status, last successful application export and catalog export, quota and cost. Periodically restore an exported point to an isolated namespace, compare a known baseline, and document recovery time. Test after version changes. Monitor backup failure and retention; verify immutable/cross-account strategy separately if implemented.

## Outstanding tasks at original stopping point

1. Run a fresh Kasten catalog backup after successful post-recovery application export; verify exported catalog and restore points.
2. Inventory duplicate PostgreSQL resources in default, old EBS volumes/snapshots, and any cost-bearing resources. Confirm they are from this lab and not used by other workloads before cleanup. Do not delete the default namespace or Kubernetes service. Delete only explicitly verified duplicate StatefulSet, service, PVC and related resources when no longer needed. Never delete backups or volumes by broad account-wide matching.
3. Remove temporary cluster-admin binding and admin service account when no longer needed; close port-forward; rotate any exposed secret.
4. If ending the lab, review EKS teardown and retained S3 costs. Do not destroy permanent backups unless the data owner approves retention expiry and separate copies exist.

## Acceptance checklist

- [ ] A new operator can bootstrap their own backend, build EKS and verify storage.
- [ ] Both backup types are exported and independently restorable.
- [ ] Correct namespace, five-row baseline and SHA256 match verified.
- [ ] Recorded RTO/RPO limitations understood.
- [ ] Backup ownership, secrets, temporary privilege and costs reviewed.
- [ ] Private screenshot archive and Terraform state excluded from public Git.

These are handover checks, not claims that every outstanding task was completed.
