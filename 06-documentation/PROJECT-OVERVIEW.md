# Project overview

## Problem and scope

A single-AZ or single-cluster failure can remove both an application and the local mechanisms used to restore it. Infrastructure as code can recreate the platform but cannot recreate business data. The experiment protects a stateful application, then removes the EKS stack and rebuilds it using surviving remote state and exported backup material.

## What is in scope

- One AWS region (`us-east-1`), two availability zones, one management EC2 host outside the recoverable VPC.
- A permanent bucket stack and recoverable EKS stack; the original cluster is intentionally destroyed.
- PostgreSQL 16 with a five-row synthetic customer table and 5 GiB gp3 PVC.
- Application backup, exported restore point, same-cluster and isolated-namespace restoration, catalog recovery, new-cluster restoration, hash comparison and new application backup.

## What is not in scope

Regional/account-wide disaster, performance at production data scale, automated failover, actual customer data, application transaction consistency beyond the five selected rows, immutable storage, exhaustive deletion of old EBS artifacts, formal production SLA. The exercise ends after successful fresh application backup/export.

## Success criteria

1. Exported application and Kasten catalog restore points exist before disaster.
2. Original Terraform EKS stack is destroyed while permanent buckets survive.
3. Fresh EKS nodes and Kasten become healthy.
4. The application is recovered into `dr-demo` and the five ordered SQL rows match the original bytes.
5. Fresh post-recovery backup and export complete.

All five criteria were observed in the original exercise. New-account replay is a separate procedure and has not been redeployed as part of packaging.
