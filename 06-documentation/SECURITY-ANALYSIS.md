# Security analysis

| Implemented control | Evidence / boundary |
|---|---|
| S3 public access block | All four settings enabled in original Terraform |
| S3 at-rest encryption | SSE-S3 (AES256); not customer-managed S3 KMS |
| Versioning | Enabled on both permanent buckets; not equivalent to immutability |
| Terraform protection | Bucket resources have prevent_destroy and force_destroy=false; not protection against privileged manual deletion |
| API restriction | Original EKS public endpoint CIDR /32 plus private endpoint access |
| EBS encryption | gp3 StorageClass encrypted=true |
| Kasten identity | IRSA trust bound to namespace/service account and audience; bucket-scoped S3 permissions |
| CSI identity | EKS Pod Identity, managed EBS CSI policy |
| PostgreSQL credentials | Secret reference in original manifest, no password embedded in that manifest |
| Kasten dashboard | SSH tunnel and short-lived Kubernetes token; temporary cluster-admin is powerful |

## Risks and improvements (not deployed)

Separate backup account and region, immutable object storage with validated retention, least-privilege administrator access, private-only cluster endpoint with authorized access path, stronger secret management and rotation, continuous database backup/PITR, monitoring and audit logs, multi-replica database design and cross-region restore test. Because Kasten role can delete backup objects and bucket protection is not immutability, do not market this as ransomware-proof. Use S3 access logs/CloudTrail where appropriate. Remove temporary admin bindings and primer privilege after tests. Review permissions and third-party licenses before publishing.

## Evidence handling

The full original screenshot archive is private. Original source files retain historical IDs and IP for provenance. Do not publish screenshots with tokens, password values, account details you do not intend to disclose, private keys or recovery passphrases. Any secret previously shown in a screenshot should be rotated/revoked. Public evidence copies are unmodified and should be reviewed again before upload.
