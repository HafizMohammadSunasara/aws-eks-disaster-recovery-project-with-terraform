# Lessons learned

- Infrastructure as code and application backup solve distinct problems. Both are needed for stateful recovery.
- A permanent stack must have a lifecycle independent of the recoverable one. Local snapshots alone are not evidence of an off-cluster backup.
- Restoring an exported application point is easier when the Kasten catalog has also been protected; keep catalog passphrase and cluster ID outside the lost environment.
- The target namespace matters. Restoring into default produced a healthy but incorrectly placed copy; checking namespace and data caught the mistake.
- Comparing exact ordered SQL exports is more credible than showing a green pod status alone.
- Backup success after recovery validates a useful operational property; it does not eliminate the need for a new catalog backup and continuous restore testing.
- The 54m33s window is measured evidence, not a production SLA. Static test rows cannot quantify transactional RPO.
- The archived Terraform contains account-specific names; a reusable handover must bootstrap remote state and update account-specific variables, not blindly apply someone else's configuration.
- Document genuine failures and corrections. They are part of engineering evidence, not defects to hide from a reviewer.
