terraform {
  backend "s3" {
    bucket       = "eks-dr-terraform-state-5a7fdd45ca7cb682f21b1ac441"
    key          = "permanent/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
