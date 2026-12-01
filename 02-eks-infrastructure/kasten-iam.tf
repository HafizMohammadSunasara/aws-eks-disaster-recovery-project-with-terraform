locals {
  kasten_bucket = "eks-dr-kasten-backup-508505d994258f5d521e9297b0"
  kasten_oidc   = trimprefix(module.eks.cluster_oidc_issuer_url, "https://")
}

resource "aws_iam_role" "kasten" {
  name = "eks-dr-kasten-backup-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = module.eks.oidc_provider_arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.kasten_oidc}:aud" = "sts.amazonaws.com"
          "${local.kasten_oidc}:sub" = "system:serviceaccount:kasten-io:kasten-aws"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "kasten_s3" {
  name = "kasten-s3-backup-access"
  role = aws_iam_role.kasten.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:GetBucketPolicy",
          "s3:GetBucketVersioning",
          "s3:ListBucketMultipartUploads"
        ]
        Resource = "arn:aws:s3:::${local.kasten_bucket}"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts"
        ]
        Resource = "arn:aws:s3:::${local.kasten_bucket}/*"
      }
    ]
  })
}

output "kasten_iam_role_arn" {
  value = aws_iam_role.kasten.arn
}
