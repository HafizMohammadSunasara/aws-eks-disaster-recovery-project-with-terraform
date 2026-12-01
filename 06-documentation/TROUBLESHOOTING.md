# Troubleshooting — original issues and practical recovery

| Symptom | Original issue / resolution | Verification |
|---|---|---|
| Terraform plan interrupted | Memory pressure/OOM observed; retried with adequate host memory and inspected system logs | Successful saved plan; do not apply a partial plan |
| Node group creation failed | Initial instance type/free-tier constraints and then standard vCPU quota; final source uses m7i-flex.large; stopped unrelated lab instances with owner approval | Two Ready workers |
| Local dashboard inaccessible | Laptop port 8080 occupied by Jenkins; local 8081 forwarded to remote 8080 | Local dashboard sign-in page |
| Kasten token creation failed | Initial service account name missing; create correct kasten-admin SA, bind temporary role, issue short-lived token | Dashboard authenticated |
| Backup profile denied | Validate role annotation, OIDC trust, exact backup bucket and S3 permissions; use IAM role auth | Profile Success, completed export |
| Restore target wrong | First rebuilt application restored into default; repeated restore explicitly into dr-demo | Pod/PVC/service and SQL rows in dr-demo |
| CloudTrail CLI list index out of range | Nested Resources column caused likely table formatter issue; switched to flat JSON fields EventTime, EventName, EventId | CloudTrail results displayed |
| Hash mismatch | Not observed in successful run; compare same ordered query and point, verify target namespace | cmp and sha256sum |

Do not terminate unrelated instances, change IAM broadly, delete state or disable security controls merely to make a lab pass. Capture the error and actual fix. See command reference for diagnostic commands.
