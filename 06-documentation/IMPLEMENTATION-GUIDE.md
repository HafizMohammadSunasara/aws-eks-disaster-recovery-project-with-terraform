# Implementation guide — from zero to verified recovery

**Audience:** a new operator who has an AWS account but has not seen the original conversations. Read this in order. Every shell command is also catalogued in [ALL-COMMANDS.md](ALL-COMMANDS.md). The original files stay unchanged in this repository; execute in a separate working copy. New-account helpers are packaging additions and have not been tested on live AWS.

## 0. Prepare a management session

Use an Ubuntu EC2 host in a different VPC from the one you will destroy. Connect over SSH. Configure a short-lived AWS identity with the permissions described in [prerequisites](PREREQUISITES.md). Confirm account and region, CLI versions, and quotas. Keep the shell session open and use a second tab for the Kasten port-forward. Do not destroy the management host.

## 1. Bootstrap the permanent stack

From the repository root execute:

```bash
export WORKDIR="$HOME/eks-dr-replay"
bash 05-disaster-recovery/prepare-new-account.sh "$WORKDIR"
cd "$WORKDIR"
terraform -chdir=01-permanent-infrastructure init
terraform -chdir=01-permanent-infrastructure validate
terraform -chdir=01-permanent-infrastructure plan -out=permanent.tfplan
terraform -chdir=01-permanent-infrastructure show permanent.tfplan
terraform -chdir=01-permanent-infrastructure apply permanent.tfplan
terraform -chdir=01-permanent-infrastructure output
```

The helper temporarily removes the hard-coded backend **only in the working copy**. The initial state is local. Review the plan: bucket, versioning, encryption and public-access-block resources for both buckets. Never destroy these during the exercise. Record the new bucket names from the outputs. On the original existing account, do not bootstrap again; the state already lives in S3.

## 2. Configure your own backend and EKS variables

Identify the management host's public IPv4 address (the address AWS sees for outbound connections). Set `ADMIN_CIDR` to that address with `/32` in the next command; do not use the author's value. The helper rewrites the archived bucket identifiers in the working copy and creates its own tfvars. Migrate local permanent state to the new S3 bucket immediately; respond to Terraform's migration prompt only after verifying the bucket. Confirm `terraform state list` succeeds after migration before continuing.

```bash
read -r -p 'Management public IPv4/32: ' ADMIN_CIDR
bash 05-disaster-recovery/configure-backends.sh "$ADMIN_CIDR"
terraform -chdir=01-permanent-infrastructure init -migrate-state
terraform -chdir=01-permanent-infrastructure state list
export BACKUP_BUCKET=$(terraform -chdir=01-permanent-infrastructure output -raw kasten_backup_bucket)
export STATE_BUCKET=$(terraform -chdir=01-permanent-infrastructure output -raw terraform_state_bucket)
```

Retain the permanent state and confirm remote state access before moving forward. Never copy state into a public repository.

## 3. Deploy recoverable EKS infrastructure

```bash
terraform -chdir=02-eks-infrastructure init
terraform -chdir=02-eks-infrastructure validate
terraform -chdir=02-eks-infrastructure plan -out=eks.tfplan
terraform -chdir=02-eks-infrastructure show eks.tfplan
terraform -chdir=02-eks-infrastructure apply eks.tfplan
terraform -chdir=02-eks-infrastructure output
aws eks update-kubeconfig --region us-east-1 --name eks-dr-cluster
kubectl get nodes -o wide
kubectl get pods -A
```

Wait for both nodes and system add-ons to be ready. Stop here if either worker is NotReady or EBS CSI/snapshot controller is unhealthy. The original final stack had 61 Terraform-managed resources; fresh account/module behavior may differ. Record VPC, endpoint, subnets and cluster identity. EKS pod identity is used for the EBS CSI role; Kasten uses a separate OIDC role.

## 4. Prepare storage and install Kasten

```bash
kubectl apply -f 03-kasten-configuration/storage.yaml
kubectl get storageclass,volumesnapshotclass
kubectl apply -f 03-kasten-configuration/k10primer.yaml
kubectl wait --for=condition=complete job/k10primer -n default --timeout=15m
kubectl logs job/k10primer -n default
```

Inspect the primer output for successful snapshot/restore tests; a completed job alone does not prove success because the archived wrapper ends with sleep. Once confirmed, remove the temporary privileged primer Job/SA/binding as a new recommended cleanup step. Do not delete the default namespace.

```bash
kubectl delete -f 03-kasten-configuration/k10primer.yaml
kubectl create namespace kasten-io
kubectl create serviceaccount kasten-aws -n kasten-io
ROLE_ARN=$(terraform -chdir=02-eks-infrastructure output -raw kasten_iam_role_arn)
kubectl annotate serviceaccount kasten-aws -n kasten-io eks.amazonaws.com/role-arn="$ROLE_ARN" --overwrite
helm repo add kasten https://charts.kasten.io/
helm repo update
helm upgrade --install k10 kasten/k10 --namespace kasten-io --version 9.0.12 -f 03-kasten-configuration/kasten-values.yaml --wait --timeout 20m
kubectl get pods,pvc -n kasten-io
```

All expected pods should be Running/Ready and PVCs Bound. Create temporary access, not a persistent public dashboard:

```bash
kubectl create serviceaccount kasten-admin -n kasten-io
kubectl create clusterrolebinding kasten-recovery-admin --clusterrole=cluster-admin --serviceaccount=kasten-io:kasten-admin
kubectl create token kasten-admin -n kasten-io --duration=1h
kubectl -n kasten-io port-forward service/gateway 8080:80
```

Run port-forward in the second tab; leave it active. On your laptop create an SSH local forwarding rule: local `8081` → remote `127.0.0.1:8080` via the management host. Open `http://127.0.0.1:8081/k10/#/` and paste the short-lived token. If laptop port 8080 is occupied by Jenkins, keep local 8081. Never publish tokens or expose the port-forward on all interfaces.

## 5. Deploy and seed the test application

In the primary terminal, create the namespace, choose a lab password and create the Kubernetes Secret without committing it. This is a fresh replay; do not reseed the recovered database. The seed SQL was reconstructed from the original archived rows, not from an original SQL file.

```bash
kubectl create namespace dr-demo
read -rs -p 'PostgreSQL lab password: ' PG_PASSWORD; echo
printf '%s' "$PG_PASSWORD" | kubectl create secret generic postgres-secret -n dr-demo --from-file=password=/dev/stdin
unset PG_PASSWORD
kubectl apply -f 04-test-application/postgres.yaml
kubectl rollout status statefulset/postgres -n dr-demo --timeout=5m
kubectl get pods,pvc,svc,statefulset -n dr-demo
kubectl exec -i -n dr-demo postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb < 04-test-application/replay-seed.sql
kubectl exec -n dr-demo postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres -d shopdb -At -c 'SELECT * FROM customers ORDER BY id;' > 06-documentation/before-disaster.txt
sha256sum 06-documentation/before-disaster.txt
```

Expected five rows and SHA256 `0eab8c3af0de47a6b93044d49c6bff13054f0a57e7cc97b967d6f7b217d7d7df`. If a table already exists, the seed fails rather than overwriting it. If output differs, inspect before proceeding.

## 6. Configure application backup and Kasten disaster recovery

Follow [BACKUP-STRATEGY.md](BACKUP-STRATEGY.md) exactly. Configure S3 location profile with IAM role authentication, create daily application policy with snapshot data export, enable Kasten DR and save its cluster ID/passphrase separately. Run both policies and verify exported restore points. A local snapshot alone is not adequate for the planned test.

## 7. Restore without destroying the cluster first

Choose an exported `dr-demo` restore point and restore into `dr-restore-test`. Select all required resources. Wait for completion, confirm the namespace and pod/PVC, and compare rows. The original drill also restored the original namespace in place before this isolated test. Only do an in-place restore on the disposable lab, never over a live production database.

## 8. Execute the deliberate disaster and recovery

Use [DISASTER-RECOVERY-RUNBOOK.md](DISASTER-RECOVERY-RUNBOOK.md), including the pre-destruction gate, saved plan review, verification that permanent storage survives, new EKS provisioning, Kasten reinstallation, exported catalog recovery and application restoration to the original namespace. Do not apply the PostgreSQL manifest or seed data on the rebuilt cluster before restore.

## 9. Validate and hand over

Verify five rows, exact byte comparison, AWS timeline, Kasten cutover and post-recovery application backup. Capture the screenshots before cleanup. Document any different versions, resource counts or timing in your own evidence rather than copying historical claims. Read [HANDOVER.md](HANDOVER.md) for operational checks and cleanup.
