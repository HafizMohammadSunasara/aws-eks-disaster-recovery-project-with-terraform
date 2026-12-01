terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = "EKS-Disaster-Recovery"
      ManagedBy = "Terraform"
      Stack     = "Permanent"
    }
  }
}

locals {
  buckets = {
    terraform-state = "eks-dr-terraform-state-"
    kasten-backup   = "eks-dr-kasten-backup-"
  }
}

resource "aws_s3_bucket" "permanent" {
  for_each = local.buckets

  bucket_prefix = each.value
  force_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "permanent" {
  for_each = aws_s3_bucket.permanent

  bucket = each.value.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "permanent" {
  for_each = aws_s3_bucket.permanent

  bucket = each.value.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "permanent" {
  for_each = aws_s3_bucket.permanent

  bucket = each.value.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "terraform_state_bucket" {
  value = aws_s3_bucket.permanent["terraform-state"].id
}

output "kasten_backup_bucket" {
  value = aws_s3_bucket.permanent["kasten-backup"].id
}
