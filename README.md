# AWS EKS Disaster Recovery Platform

![Built. Destroyed. Recovered.](07-architecture/01-hero.png)

**A real destructive recovery exercise — not just a deployment walkthrough.**

Built by **Hafiz Mohammad Sunasara** | Cloud & DevOps engineering portfolio | December 2026

[GitHub profile](https://github.com/HafizMohammadSunasara) · [LinkedIn](https://www.linkedin.com/in/hafiz-mohammad-sunasara-118756366/) · [Full implementation guide](06-documentation/IMPLEMENTATION-GUIDE.md) · [Command reference](06-documentation/ALL-COMMANDS.md) · [Recovery runbook](06-documentation/DISASTER-RECOVERY-RUNBOOK.md)

## The business problem

A Kubernetes cluster is disposable; business data is not. Rebuilding compute and networking from Terraform does not automatically recover a database. This project separates durable backup storage from replaceable infrastructure, protects a stateful PostgreSQL workload, deliberately destroys the recoverable EKS stack, then reconstructs it and restores the Kasten catalog and the application.

## Verified outcome

| Measure | Observed result |
|---|---|
| Terraform resources destroyed | 61 |
| Terraform resources recreated | 61 |
| Original test customer rows recovered | 5/5 |
| Lost test customer rows | 0/5 |
| SHA256 / byte comparison | Identical across four archived exports |
| DeleteCluster request → recovered SQL export | 54m 33s |
| Recorded drill start → recovered SQL export | 1h 3m 58s |
| Post-recovery application backup + export | Completed; parent action 2m 03s |

These results describe this controlled lab, not a production SLA. The measured window is not exact downtime or guaranteed RTO; five unchanged rows do not establish a zero-time RPO. Old EBS artifacts were not independently audited for deletion. See the [measurement analysis](06-documentation/RTO-RPO-ANALYSIS.md).

## Architecture

![Architecture](07-architecture/02-architecture.png)

- **Permanent stack:** two versioned, SSE-S3 encrypted S3 buckets, one for Terraform state and one for Kasten exports; Terraform destruction protection on the bucket resources.
- **Recoverable stack:** AWS VPC (two AZs, four subnets, single NAT), EKS 1.35, managed EC2 nodes, EBS CSI and snapshot controller, scoped IAM role for Kasten via IRSA.
- **Application:** PostgreSQL 16 StatefulSet in `dr-demo`, headless service, gp3 5 GiB PVC.
- **Recovery:** Veeam Kasten 9.0.12 exports application restore points and catalog backup to S3; rebuild EKS before restoring the catalog and workload.

## Proof, not promises

| Milestone | Original evidence |
|---|---|
| Original EKS health | [Worker nodes](08-evidence/004-original-eks-worker-nodes.png) |
| Exported restore point | [Export evidence](08-evidence/050-exported-restore-point.png) |
| Isolated restore | [Comparison](08-evidence/059-isolated-data-integrity.png) |
| Infrastructure destroyed | [Terraform output](08-evidence/073-terraform-destroy-completed.png), [no EKS clusters](08-evidence/075-no-eks-clusters.png) |
| Backup survived | [S3 console](08-evidence/077-s3-buckets-survived.png) |
| Recreated EKS | [Terraform output](08-evidence/080-terraform-recreation-completed.png) |
| Catalog recovered | [Kasten recovery](08-evidence/088-catalog-recovery-completed.png) |
| Database restored | [SQL output](08-evidence/093-postgresql-recovered-original-namespace.png) |
| Exact data match | [SHA256 and cmp](08-evidence/094-final-sha256-match.png) |
| Recovery timeline | [CloudTrail and file timestamps](08-evidence/096-cloudtrail-timeline.png) |
| Backup after recovery | [All actions complete](08-evidence/098-fresh-post-recovery-backup-export.png) |

![Recovery results](07-architecture/07-results.png)

## Reproduce from a fresh AWS account

**Do not apply the archived Terraform directly.** It contains original bucket names and the original management IP. They are retained for evidence, not portable defaults. The [implementation guide](06-documentation/IMPLEMENTATION-GUIDE.md) creates a separate working copy, bootstraps your own state bucket, and configures your own backup bucket and management CIDR. It also explains every dashboard operation and safety gate. Use a dedicated lab account; EKS, NAT, EC2 and storage incur charges.

1. Read [prerequisites](06-documentation/PREREQUISITES.md).
2. Use the [implementation guide](06-documentation/IMPLEMENTATION-GUIDE.md) to provision and seed PostgreSQL.
3. Set up [backup and catalog recovery](06-documentation/BACKUP-STRATEGY.md), validate exported restore points, and test an isolated restore.
4. Follow the [destructive recovery runbook](06-documentation/DISASTER-RECOVERY-RUNBOOK.md) only after passing every preflight gate.
5. Validate using the [command reference](06-documentation/ALL-COMMANDS.md) and the scripts in `09-validation/`.

## Repository map

| Path | Responsibility |
|---|---|
| `01-permanent-infrastructure` | Original bucket stack and remote backend |
| `02-eks-infrastructure` | Original VPC, EKS, CSI IAM, Kasten IRSA and provider lock |
| `03-kasten-configuration` | Original Helm values, storage classes and vendor primer |
| `04-test-application` | Original PostgreSQL manifest plus clearly labelled replay SQL |
| `05-disaster-recovery` | Added guarded bootstrap, recovery and inventory helpers |
| `06-documentation` | Implementation, handover, troubleshooting and original data exports |
| `07-architecture` | Eight editable SVG diagrams and PNG counterparts |
| `08-evidence` | Selected real execution screenshots |
| `09-validation` | Offline evidence checks, provenance manifest and live inventory checks |
| `.github/workflows` | Offline checks and Terraform validation workflow; no deployment |

## Independently verify the archived evidence

```bash
bash 09-validation/verify-evidence.sh
sha256sum -c 09-validation/ORIGINAL-SOURCE.sha256
```

The four 151-byte exports match SHA256 `0eab8c3af0de47a6b93044d49c6bff13054f0a57e7cc97b967d6f7b217d7d7df`.

## What is original, what is added?

The 21 uploaded files are preserved byte-for-byte (see the manifest). New documentation, diagrams, portability helpers, CI and replay SQL are packaging additions; they were not used in the original live drill. Historical Terraform drafts are preserved but inactive. No new AWS deployment was performed during packaging. The complete original screenshot collection is distributed separately in the private evidence folder; publish only this repository after review.

## Security and limitations

No live credentials are needed in Git. Use an operator-generated PostgreSQL password, keep the catalog recovery passphrase outside the cluster, restrict API access, and retain an independently secured backup. This lab uses a single NAT, one database replica, one AWS region and non-immutable S3 exports; it does not demonstrate regional failover or ransomware-proof recovery. Fresh catalog backup and orphaned-volume cleanup were not completed in the recorded run. See [security](06-documentation/SECURITY-ANALYSIS.md) and [handover](06-documentation/HANDOVER.md).

**Infrastructure is replaceable. Data is not.**
