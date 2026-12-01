# Backup strategy and dashboard operations

## A. S3 location profile

1. In Kasten, select **Profiles → Location → New Profile**.
2. Select Amazon S3, name `aws-s3-backup`, enable IAM role authentication, region `us-east-1` and the backup bucket created by your permanent stack (not the state bucket).
3. Validate and save; expect Success. Original bucket name is present in archived Terraform and screenshot evidence. No static AWS keys are required.
4. Immutability was disabled in this drill. For production, use a separate immutable design and validate its retention semantics before relying on it.

## B. Application policy

| Field | Original setting |
|---|---|
| Name | postgres-dr-backup |
| Protected namespace | dr-demo |
| Action | Snapshot and export |
| Frequency | Daily (`@daily`) |
| Retention | 3 daily / 4 weekly / 12 monthly / 7 yearly |
| Destination | aws-s3-backup |
| Export mode | Snapshot data, not just references |
| Workload | PostgreSQL StatefulSet, related resources and PVC |

In **Policies → Policies → New Policy**, choose the fields above. Select only `dr-demo` by namespace. Enable backup via snapshot exports, select the location profile and snapshot data export in Advanced Export Settings; verify summary before saving. The original UI policy was not exported as source YAML in the uploaded archive, so this guide describes the recorded configuration rather than inventing an original manifest.

Choose **Run Once** on `postgres-dr-backup`. Confirm the parent action, Backup and Export complete. In Restore Points, select `dr-demo`, then choose a point whose type is **Exported**. Record its name and time. Original manual point was `scheduled-qjbv28kmk2`, created Dec 1 at approximately 05:03 IST. An additional scheduled export followed. Never treat the snapshot-only entry as proof of S3 data export.

## C. Kasten catalog disaster recovery

In Settings, find Kasten Disaster Recovery setup. Select `aws-s3-backup`, use the passphrase method and save a strong unique passphrase outside the cluster, together with the displayed cluster ID and bucket. Choose the configuration that exports local catalog snapshots to S3. Enable; check the generated `k10-disaster-recovery-policy`, originally scheduled hourly. Run it once and confirm completion. Keep a catalog backup that includes the desired application restore point; rerun it after the application export if needed. The original cluster ID is preserved in the archived text file; a new replay generates a different value.

## D. Isolated restore gate

From Restore Points pick the exported application point, select Restore, and explicitly choose or create `dr-restore-test` as target namespace. Confirm all expected resources and wait for the Restore action to complete. The new namespace must have a ready pod and bound PVC. Compare SQL data to the original export using `verify-live.sh` or the command reference; do not proceed if the compare fails.

## E. Evidence

Check the S3 prefix and object listing after both exports. Object counts demonstrate storage persisted but do not by themselves demonstrate recoverability. Only a restore plus comparison establishes the tested result. Keep the Kasten passphrase, credentials and state outside Git. Relevant original screenshots are indexed in `08-evidence/README.md`.

References: [Kasten application protection](https://docs.kasten.io/latest/usage/protect/), [application restore](https://docs.kasten.io/latest/usage/restore/), [Kasten DR](https://docs.kasten.io/latest/operating/dr/).
