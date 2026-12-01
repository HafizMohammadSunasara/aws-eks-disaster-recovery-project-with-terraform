# All commands — execution order

One explanation sentence follows each command block; multiline blocks are single logical operations. This is the complete curated runbook command set, not a verbatim shell-history dump. Dashboard-only steps are described in the linked guides. Original commands are retained where evidenced; new-account bootstrap, seed SQL, safety checks and cleanup are packaging additions. Run in a dedicated lab, from the working root unless stated otherwise. Never execute the whole file as a script.

## 01 — Prerequisites and identity

```bash
aws --version
```
Checks the installed AWS CLI version.

```bash
terraform version
```
Checks the Terraform binary version.

```bash
kubectl version --client
```
Checks the Kubernetes client version.

```bash
helm version
```
Checks the Helm version.

```bash
jq --version
```
Checks the JSON processing utility used by the primer.

```bash
python3 --version
```
Checks the interpreter required by the portability helper.

```bash
aws sts get-caller-identity
```
Confirms the active AWS account and identity.

```bash
aws configure get region
```
Checks the default AWS region.

```bash
aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A --region us-east-1
```
Reads the standard on-demand EC2 vCPU quota.

```bash
free -h
```
Inspects available management host memory.

```bash
sudo dmesg -T | grep -iE "out of memory|killed process"
```
Checks for operating-system memory pressure evidence.

## 02 — Fresh account bootstrap (packaging additions)

```bash
export WORKDIR="$HOME/eks-dr-replay"
```
Sets a new working directory for this operator.

```bash
bash 05-disaster-recovery/prepare-new-account.sh "$WORKDIR"
```
Copies the original configuration without changing the repository.

```bash
cd "$WORKDIR"
```
Enters the new working directory.

```bash
terraform -chdir=01-permanent-infrastructure init
```
Initializes the permanent stack with a local backend for bootstrap.

```bash
terraform -chdir=01-permanent-infrastructure validate
```
Checks the Terraform configuration.

```bash
terraform -chdir=01-permanent-infrastructure plan -out=permanent.tfplan
```
Creates a saved plan for durable buckets.

```bash
terraform -chdir=01-permanent-infrastructure show permanent.tfplan
```
Displays the plan for manual review.

```bash
terraform -chdir=01-permanent-infrastructure apply permanent.tfplan
```
Creates the reviewed permanent resources.

```bash
terraform -chdir=01-permanent-infrastructure output
```
Displays the new state and backup bucket names.

```bash
read -r -p 'Management public IPv4/32: ' ADMIN_CIDR
```
Collects the operator management CIDR.

```bash
bash 05-disaster-recovery/configure-backends.sh "$ADMIN_CIDR"
```
Configures new-account bucket identifiers and API CIDR in the working copy.

```bash
terraform -chdir=01-permanent-infrastructure init -migrate-state
```
Migrates the local state to the new S3 backend after confirmation.

```bash
terraform -chdir=01-permanent-infrastructure state list
```
Verifies access to the permanent stack state.

```bash
export BACKUP_BUCKET=$(terraform -chdir=01-permanent-infrastructure output -raw kasten_backup_bucket)
```
Stores the actual backup bucket name in the shell.

```bash
export STATE_BUCKET=$(terraform -chdir=01-permanent-infrastructure output -raw terraform_state_bucket)
```
Stores the actual state bucket name in the shell.

## 03 — Recoverable EKS deployment

```bash
terraform -chdir=02-eks-infrastructure init
```
Initializes EKS providers, modules and remote state.

```bash
terraform -chdir=02-eks-infrastructure validate
```
Checks recoverable stack configuration.

```bash
terraform -chdir=02-eks-infrastructure plan -out=eks.tfplan
```
Creates an EKS deployment plan.

```bash
terraform -chdir=02-eks-infrastructure show eks.tfplan
```
Displays the saved plan for review.

```bash
terraform -chdir=02-eks-infrastructure apply eks.tfplan
```
Creates the reviewed recoverable infrastructure.

```bash
terraform -chdir=02-eks-infrastructure output
```
Displays cluster endpoint, VPC, subnets and role outputs.

```bash
terraform -chdir=02-eks-infrastructure state list
```
Lists Terraform-managed recoverable resources.

```bash
aws eks update-kubeconfig --region us-east-1 --name eks-dr-cluster
```
Updates kubeconfig for the lab cluster.

```bash
kubectl config current-context
```
Confirms the selected cluster context.

```bash
kubectl get nodes -o wide
```
Verifies both worker nodes and their identities.

```bash
kubectl get pods -A
```
Checks system and workload pod status.

```bash
aws eks describe-cluster --region us-east-1 --name eks-dr-cluster --query 'cluster.{status:status,endpoint:endpoint,vpc:resourcesVpcConfig.vpcId}'
```
Reads the actual cluster status, endpoint and VPC.

## 04 — Storage, Kasten and temporary dashboard access

```bash
kubectl apply -f 03-kasten-configuration/storage.yaml
```
Creates the encrypted gp3 StorageClass and Kasten VolumeSnapshotClass.

```bash
kubectl get storageclass,volumesnapshotclass
```
Lists Kubernetes storage and snapshot classes.

```bash
kubectl apply -f 03-kasten-configuration/k10primer.yaml
```
Starts the archived vendor CSI primer job.

```bash
kubectl wait --for=condition=complete job/k10primer -n default --timeout=15m
```
Waits for the primer Job to finish.

```bash
kubectl logs job/k10primer -n default
```
Inspects actual CSI snapshot and restore test results.

```bash
kubectl delete -f 03-kasten-configuration/k10primer.yaml
```
Removes the temporary primer resources after successful review.

```bash
kubectl create namespace kasten-io
```
Creates the Kasten namespace.

```bash
kubectl create serviceaccount kasten-aws -n kasten-io
```
Creates the Kasten workload identity service account.

```bash
ROLE_ARN=$(terraform -chdir=02-eks-infrastructure output -raw kasten_iam_role_arn)
```
Reads the current cluster-specific Kasten IAM role ARN.

```bash
kubectl annotate serviceaccount kasten-aws -n kasten-io eks.amazonaws.com/role-arn="$ROLE_ARN" --overwrite
```
Associates the service account with its IRSA role.

```bash
helm repo add kasten https://charts.kasten.io/
```
Registers the official Kasten chart repository.

```bash
helm repo update
```
Refreshes Helm chart metadata.

```bash
helm upgrade --install k10 kasten/k10 --namespace kasten-io --version 9.0.12 -f 03-kasten-configuration/kasten-values.yaml --wait --timeout 20m
```
Installs the recorded Kasten version with archived values.

```bash
kubectl get pods,pvc -n kasten-io
```
Checks Kasten pod readiness and persistent storage.

```bash
kubectl get serviceaccounts -n kasten-io
```
Lists service accounts for identity troubleshooting.

```bash
kubectl create serviceaccount kasten-admin -n kasten-io
```
Creates a temporary dashboard operator service account.

```bash
kubectl create clusterrolebinding kasten-recovery-admin --clusterrole=cluster-admin --serviceaccount=kasten-io:kasten-admin
```
Grants temporary privileged recovery access in this disposable lab.

```bash
kubectl create token kasten-admin -n kasten-io --duration=1h
```
Issues a short-lived dashboard token that must not be published.

```bash
kubectl -n kasten-io port-forward service/gateway 8080:80
```
Runs a loopback-only dashboard tunnel endpoint in a separate terminal.

## 05 — PostgreSQL and baseline

```bash
kubectl create namespace dr-demo
```
Creates the application namespace.

```bash
read -rs -p 'PostgreSQL lab password: ' PG_PASSWORD; echo
```
Collects a new password without printing it.

```bash
printf '%s' "$PG_PASSWORD" | kubectl create secret generic postgres-secret -n dr-demo --from-file=password=/dev/stdin
```
Creates the Kubernetes password Secret from standard input.

```bash
unset PG_PASSWORD
```
Removes the password variable from the shell.

```bash
kubectl apply -f 04-test-application/postgres.yaml
```
Deploys the original PostgreSQL StatefulSet and headless service.

```bash
kubectl rollout status statefulset/postgres -n dr-demo --timeout=5m
```
Waits for the database workload to become ready.

```bash
kubectl get pods,pvc,svc,statefulset -n dr-demo
```
Checks database workload, service and persistent volume claim.

```bash
kubectl exec -i -n dr-demo postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb < 04-test-application/replay-seed.sql
```
Seeds a new database using replay SQL reconstructed from the archived rows.

```bash
kubectl exec -n dr-demo postgres-0 -- psql -U postgres -d shopdb -c "SELECT * FROM customers ORDER BY id;"
```
Displays the five ordered customer rows.

```bash
kubectl exec -n dr-demo postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb -At -c "SELECT * FROM customers ORDER BY id;" > 06-documentation/before-disaster.txt
```
Writes the deterministic baseline query output.

```bash
sha256sum 06-documentation/before-disaster.txt
```
Records the original test-data SHA256 digest.

## 06 — Application and catalog backups (configure in dashboard first)

```bash
kubectl get policies -n kasten-io
```
Lists the application and Kasten disaster recovery policies.

```bash
aws s3 ls "s3://$BACKUP_BUCKET/" --recursive --human-readable --summarize | tail -5
```
Summarizes objects stored in the actual backup bucket.

```bash
aws s3api get-bucket-versioning --bucket "$BACKUP_BUCKET"
```
Checks backup bucket versioning.

```bash
aws s3api get-public-access-block --bucket "$BACKUP_BUCKET"
```
Checks backup bucket public access block.

```bash
read -r -p 'Original Kasten cluster ID: ' ORIGINAL_CLUSTER_ID
```
Collects the cluster ID displayed by Kasten DR setup.

```bash
printf '%s\n' "$ORIGINAL_CLUSTER_ID" > 06-documentation/original-cluster-id.txt
```
Records the cluster identifier without storing the DR passphrase.

Follow [BACKUP-STRATEGY.md](BACKUP-STRATEGY.md) for the location profile, daily policy, exported data setting, hourly catalog policy and manual Run Once actions.

## 07 — Same-cluster and isolated restore (dashboard first)

```bash
kubectl exec -n dr-demo postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb -At -c "SELECT * FROM customers ORDER BY id;" > 06-documentation/after-restore.txt
```
Captures output after an optional disposable in-place restore.

```bash
cmp 06-documentation/before-disaster.txt 06-documentation/after-restore.txt
```
Compares the same-cluster restore with the baseline.

```bash
kubectl get pods,pvc,svc -n dr-restore-test
```
Checks restored resources in the isolated namespace.

```bash
kubectl exec -n dr-restore-test postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb -At -c "SELECT * FROM customers ORDER BY id;" > 06-documentation/isolated-restore.txt
```
Captures the isolated restore SQL output.

```bash
sha256sum 06-documentation/before-disaster.txt 06-documentation/isolated-restore.txt
```
Compares baseline and isolated restore hashes.

```bash
cmp 06-documentation/before-disaster.txt 06-documentation/isolated-restore.txt
```
Checks exact byte equality before the destructive test.

## 08 — Disaster preflight and destruction (DANGER: approved lab only)

```bash
aws sts get-caller-identity
```
Reconfirms the account before destructive work.

```bash
kubectl config current-context
```
Reconfirms the cluster before destructive work.

```bash
kubectl get pv,pvc -A
```
Inventories persistent volumes and claims.

```bash
kubectl get volumesnapshot -A
```
Inventories namespaced snapshots.

```bash
kubectl get volumesnapshotcontent
```
Inventories cluster-scoped snapshot content.

```bash
kubectl get svc -A
```
Identifies services before infrastructure teardown.

```bash
aws s3 ls "s3://$BACKUP_BUCKET/" --recursive --human-readable --summarize | tail -5
```
Records the pre-destruction backup object count and total size.

```bash
OLD_VPC=$(terraform -chdir=02-eks-infrastructure output -raw vpc_id)
```
Records the original VPC identifier in the active shell.

```bash
date -u +%Y-%m-%dT%H:%M:%SZ > 06-documentation/disaster-start.txt
```
Records the start of the controlled disaster exercise.

```bash
bash 05-disaster-recovery/plan-destroy.sh
```
Creates and displays a guarded EKS-only destruction plan after typed confirmation.

```bash
terraform -chdir=02-eks-infrastructure show eks-destroy.tfplan
```
Reviews every planned resource deletion before approval.

```bash
terraform -chdir=02-eks-infrastructure apply eks-destroy.tfplan
```
Destroys only the reviewed EKS stack after all recovery gates pass.

```bash
terraform -chdir=02-eks-infrastructure state list
```
Checks the recoverable state after destruction.

```bash
aws eks list-clusters --region us-east-1
```
Verifies the original EKS cluster is absent.

```bash
aws ec2 describe-vpcs --region us-east-1 --filters "Name=vpc-id,Values=$OLD_VPC" --query 'Vpcs[].VpcId'
```
Checks whether the old VPC remains.

```bash
aws s3 ls "s3://$BACKUP_BUCKET/" --recursive --human-readable --summarize | tail -5
```
Verifies the backup objects survived the destruction.

## 09 — Recreate infrastructure and Kasten

```bash
terraform -chdir=02-eks-infrastructure plan -out=eks-recovery.tfplan
```
Plans recreation of the recoverable stack.

```bash
terraform -chdir=02-eks-infrastructure show eks-recovery.tfplan
```
Reviews the recreation plan.

```bash
terraform -chdir=02-eks-infrastructure apply eks-recovery.tfplan
```
Rebuilds the approved EKS infrastructure.

```bash
aws eks update-kubeconfig --region us-east-1 --name eks-dr-cluster
```
Refreshes kubeconfig for the new cluster endpoint.

```bash
kubectl get nodes -o wide
```
Verifies the replacement worker nodes.

```bash
kubectl get pods -A
```
Checks replacement cluster system health.

Repeat section 04 for the replacement cluster and follow [DISASTER-RECOVERY-RUNBOOK.md](DISASTER-RECOVERY-RUNBOOK.md) to recover the exported catalog and the application without reseeding PostgreSQL.

## 10 — Final integrity, timing and ownership

```bash
kubectl get pods,pvc,svc,statefulset -n dr-demo
```
Verifies the recovered application in its intended namespace.

```bash
kubectl exec -n dr-demo postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb -At -c "SELECT * FROM customers ORDER BY id;" > 06-documentation/after-disaster.txt
```
Captures the recovered test data from the replacement cluster.

```bash
sha256sum 06-documentation/before-disaster.txt 06-documentation/after-disaster.txt
```
Displays both original and recovered SHA256 values.

```bash
test -s 06-documentation/before-disaster.txt && test -s 06-documentation/after-disaster.txt && cmp 06-documentation/before-disaster.txt 06-documentation/after-disaster.txt && echo "SUCCESS: All original customer records recovered without data loss"
```
Checks that both files are nonempty and byte-identical.

```bash
for EVENT in DeleteCluster CreateCluster; do
  echo "===== $EVENT ====="
  aws cloudtrail lookup-events --region us-east-1 --lookup-attributes AttributeKey=EventName,AttributeValue="$EVENT" --query 'Events[].[EventTime,EventName,EventId]' --output json --no-cli-pager
done
```
Retrieves CloudTrail create/delete event times without nested table formatting.

```bash
TZ=Asia/Kolkata stat -c '%n : %y' 06-documentation/before-disaster.txt 06-documentation/after-disaster.txt
```
Displays database export modification times in IST.

```bash
kubectl get configmap -n kasten-io k10-dr-remove-to-get-ownership
```
Checks the Kasten recovery ownership guard.

```bash
kubectl delete configmap -n kasten-io k10-dr-remove-to-get-ownership
```
Transfers maintenance ownership only after the old Kasten instance is permanently gone.

```bash
kubectl get nodes
```
Checks worker readiness after cutover.

```bash
kubectl get pods -n kasten-io
```
Checks Kasten health after cutover.

```bash
kubectl get pods,pvc,svc -n dr-demo
```
Checks recovered application health after cutover.

```bash
kubectl get policies -n kasten-io
```
Checks the restored policy status.

```bash
aws s3 ls "s3://$BACKUP_BUCKET/" --recursive --human-readable --summarize | tail -5
```
Summarizes backup objects after fresh application export.

Run the application policy once in the dashboard and confirm Backup and Export complete; fresh catalog backup remains a recommended follow-up.

## 11 — Offline validation and recommended handover

```bash
bash 09-validation/verify-evidence.sh
```
Verifies the four archived original exports when run in the original repository.

```bash
sha256sum -c 09-validation/ORIGINAL-SOURCE.sha256
```
Verifies byte preservation of all 21 original source files in the original repository.

```bash
bash 09-validation/verify-live.sh 06-documentation/before-disaster.txt dr-demo
```
Compares the current application rows with an approved baseline.

```bash
kubectl get pods,pvc,svc,statefulset -n default
```
Inventories the accidental duplicate restore without deleting anything.

```bash
aws ec2 describe-volumes --region us-east-1 --filters Name=status,Values=available
```
Lists unattached volumes for manual provenance review without deletion.

```bash
aws ec2 describe-snapshots --region us-east-1 --owner-ids self
```
Lists account-owned snapshots for manual review without deletion.

```bash
kubectl delete clusterrolebinding kasten-recovery-admin
```
Revokes temporary cluster-admin privileges after recovery operations finish.

```bash
kubectl delete serviceaccount kasten-admin -n kasten-io
```
Removes the temporary dashboard operator identity after use.
