provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "eks-k8s-dashboards-lab"
      ManagedBy = "terraform"
      Target    = "aws"
    }
  }
}

# Kubernetes/Helm/kubectl auth uses `aws eks get-token` via an exec plugin
# rather than `data.aws_eks_cluster_auth`, so no token is ever written to
# Terraform state.
locals {
  exec_args = [
    "eks", "get-token",
    "--cluster-name", module.eks_cluster.cluster_name,
    "--region", var.aws_region,
  ]
}

provider "kubernetes" {
  host                   = module.eks_cluster.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks_cluster.cluster_certificate_authority_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.exec_args
  }
}

provider "helm" {
  kubernetes = {
    host                   = module.eks_cluster.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks_cluster.cluster_certificate_authority_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = local.exec_args
    }
  }
}

# lazy_load defers kubeconfig resolution to first use: on a from-scratch
# `terraform apply`, the cluster this provider points at doesn't exist yet
# when providers are configured, so eager resolution would fail.
provider "kubectl" {
  host                   = module.eks_cluster.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks_cluster.cluster_certificate_authority_data)
  load_config_file       = false
  lazy_load              = true

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.exec_args
  }
}
