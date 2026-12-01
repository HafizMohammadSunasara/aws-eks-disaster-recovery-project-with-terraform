#!/usr/bin/env bash
set -euo pipefail
aws sts get-caller-identity
aws eks list-clusters --region us-east-1
kubectl config current-context
kubectl get nodes
kubectl get pods -n kasten-io
kubectl get pods,pvc,svc,statefulset -n dr-demo
kubectl get policies -n kasten-io
