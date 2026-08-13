terraform {
  required_version = ">= 1.9"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.2"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.2"
    }
    kubectl = {
      source  = "alekc/kubectl"
      version = "~> 2.4"
    }
  }

  # No `aws` provider - deliberately. Nothing in this directory or the
  # modules it calls references an AWS resource, so `terraform init` for the
  # local target never even downloads the AWS provider plugin, let alone
  # needs AWS credentials.
}
