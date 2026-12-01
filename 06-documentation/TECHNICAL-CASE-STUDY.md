# Technical case study

**Author:** Hafiz Mohammad Sunasara  
**Exercise:** AWS EKS Disaster Recovery Platform, Dec 1–2, 2026

## Challenge

A stateful Kubernetes application must survive a deliberate infrastructure loss. The solution must be able to recreate infrastructure and recover both the backup platform catalog and the application data, while retaining inspectable evidence of the result.

## Design decision

Separate the S3 state/backup buckets from the EKS stack. Use Terraform modules for reproducible infrastructure, Kubernetes CSI snapshots and Kasten exports for stateful recovery, and IRSA/Pod Identity instead of static cloud keys. Use a small synthetic dataset with deterministic ordering to verify correctness.

## Execution

Provisioned two private EKS workers and a PostgreSQL StatefulSet, configured Kasten policies, ran same-cluster and isolated restores, and compared the SQL output. Destroyed 61 Terraform resources and verified the old EKS/VPC were absent while S3 objects persisted. Recreated 61 resources, installed Kasten, restored an exported catalog snapshot and recovered PostgreSQL in the intended namespace. Verified all five rows and SHA256. Transferred recovery maintenance ownership and ran a fresh successful application backup/export.

## Results and business value

The exercise demonstrates a repeatable recovery approach, separation of failure domains, practical troubleshooting and evidence-driven validation. The measured DeleteCluster-to-SQL window was 54m33s. The broader drill-start-to-SQL window was 1h3m58s. Both are proxies. Five test rows survived unchanged, not a zero-time RPO claim. A real production design would need independent immutable backup, cross-region/account recovery, continuously tested recovery objectives and a larger transactional workload.

![Recovery results](../07-architecture/07-results.png)

Original sources and evidence are retained in the repository and companion private archive. The project was inspired by an Al Nafi training lab; the expanded destructive recovery experiment is the recorded implementation. The lab document itself is private source material.
