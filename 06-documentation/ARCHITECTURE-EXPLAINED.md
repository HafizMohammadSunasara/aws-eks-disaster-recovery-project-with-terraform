# Architecture explained

![Network layout](../07-architecture/03-network.png)

## Control plane versus data plane

Terraform runs on the separate management host and talks to AWS APIs. The EKS managed control plane is not the worker subnet itself. The VPC contains two public subnets (10.50.1.0/24, 10.50.2.0/24) and two private subnets (10.50.11.0/24, 10.50.12.0/24) in two AZs. The VPC CIDR is 10.50.0.0/16. Public routing provides an Internet gateway and a single NAT for private outbound traffic. The workers run in the private subnets. API endpoint supports private access and public access limited to the management CIDR.

## Storage and identity

The EBS CSI driver provisions encrypted gp3 storage; the snapshot controller manages VolumeSnapshot resources. EBS CSI uses EKS Pod Identity, while Kasten's `kasten-aws` service account uses IRSA via the cluster OIDC provider. PostgreSQL mounts a 5 GiB persistent volume and exposes a headless service. The Kasten policy exports protected resources and volume data to its backup bucket; Kasten's own DR policy exports catalog backup. The state bucket stores independent `permanent/` and `eks/` Terraform state keys. S3 buckets are regional services outside the recoverable VPC, not inside a subnet.

![Backup data flow](../07-architecture/04-backup.png)

## Separation and recovery

Destroy the recoverable stack only. The management host and durable buckets remain. Terraform creates the new control plane, node group, network and IAM roles. Update kubeconfig and reinstall Kasten, re-establish identity and location profile, recover catalog from exported snapshot and restore the workload. Restore points are associated with the original cluster identity; recovery passphrase is required. See the [runbook](DISASTER-RECOVERY-RUNBOOK.md).

No cross-region replication, Multi-AZ database failover, second NAT, immutable backups or production traffic layer was deployed. Diagrams describe the recorded topology, not a production reference architecture.
