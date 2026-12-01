# Prerequisites

| Requirement | Original exercise / guidance |
|---|---|
| AWS account | Dedicated disposable lab account recommended; billing enabled |
| Region | us-east-1 (hard-coded in original code) |
| Management host | Ubuntu EC2 outside the recoverable VPC; original SSH public IPv4 is archived in tfvars |
| Terraform | 1.17.2 observed; code requires >= 1.10.0 and S3 lockfile support |
| Providers and modules | AWS provider lockfiles preserved; VPC 6.8.0, EKS 21.24.2 |
| CLI tools | AWS CLI v2, kubectl compatible with EKS 1.35, Helm >= 3.18.0 for primer, jq, Python 3, Bash, GNU coreutils |
| Cluster | EKS 1.35; 2 x m7i-flex.large on-demand managed workers; 50 GiB node disks requested |
| Backup | Kasten Helm chart 9.0.12; verify licensing, supported Kubernetes versions and registry availability |
| IAM | Authority to create VPC, EC2, EKS, KMS, IAM, S3, EBS, CloudWatch resources and pass required roles; use short-lived identity |
| Networking | Management public IPv4 /32, outbound AWS APIs/registries, local SSH tunnel |
| Quotas | On-demand standard vCPU quota must accommodate workers plus management and other instances; original drill hit a quota limit |
| Secret custody | Password manager for PostgreSQL password and Kasten DR passphrase; retain original cluster ID and bucket name offline |

Check versions with the commands in `ALL-COMMANDS.md`; install using the official vendor instructions rather than executing unverified install snippets. Use a compatible release if archived versions become unsupported, and document the deviation before reproducing. Do not reuse the author's bucket names, IP, cluster identity or state. Make sure no pre-existing resources have the same fixed names in the selected account and region. EKS, NAT gateways, instances, EBS and S3 cost money even when idle. Set a budget and teardown plan before starting.

Official references: [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), [Terraform](https://developer.hashicorp.com/terraform/install), [kubectl](https://kubernetes.io/docs/tasks/tools/), [Helm](https://helm.sh/docs/intro/install/), [Kasten](https://docs.kasten.io/latest/).
