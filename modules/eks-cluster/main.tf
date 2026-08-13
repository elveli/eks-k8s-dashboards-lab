data "aws_availability_zones" "available" {
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)
}

################################################################################
# VPC - single NAT gateway.
#
# A NAT-free (VPC-endpoints-only) variant was considered and rejected: Helm
# charts and images for this lab come from ghcr.io, kubernetes-sigs.github.io
# and skyhook-io.github.io, none of which are AWS services a VPC endpoint can
# reach. Avoiding NAT entirely would mean mirroring every external chart and
# image into ECR, which is out of scope for a lab. A single NAT gateway is the
# cheapest option that still reaches the public internet.
################################################################################
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.6"

  name = var.name
  cidr = var.vpc_cidr

  azs             = local.azs
  private_subnets = [for i, az in local.azs : cidrsubnet(var.vpc_cidr, 4, i)]
  public_subnets  = [for i, az in local.azs : cidrsubnet(var.vpc_cidr, 8, i + 48)]

  enable_nat_gateway = true
  single_nat_gateway = true

  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }

  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
  }

  tags = var.tags
}

################################################################################
# EKS cluster
################################################################################
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.24"

  name               = var.name
  kubernetes_version = var.kubernetes_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  endpoint_public_access  = true
  endpoint_private_access = true

  # Access entries, not the aws-auth ConfigMap.
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = true

  enable_irsa = true

  # Every addon version pinned explicitly (verified via
  # `aws eks describe-addon-versions` for kubernetes_version 1.36) rather than
  # left on most_recent, so a re-apply months from now doesn't silently drift.
  addons = {
    vpc-cni = {
      most_recent    = false
      addon_version  = "v1.22.4-eksbuild.3"
      before_compute = true
    }
    kube-proxy = {
      most_recent   = false
      addon_version = "v1.36.0-eksbuild.14"
    }
    coredns = {
      most_recent   = false
      addon_version = "v1.14.3-eksbuild.3"
    }
    aws-ebs-csi-driver = {
      most_recent              = false
      addon_version            = "v1.63.1-eksbuild.1"
      service_account_role_arn = module.ebs_csi_irsa.arn
    }
    # Without this, the HPA in modules/sample-apps has no CPU metrics source
    # and can never scale - EKS doesn't ship metrics-server by default.
    metrics-server = {
      most_recent   = false
      addon_version = "v0.9.0-eksbuild.5"
    }
  }

  eks_managed_node_groups = {
    default = {
      instance_types = var.node_instance_types
      capacity_type  = var.node_capacity_type
      ami_type       = "AL2023_x86_64_STANDARD"

      min_size     = var.node_min_size
      max_size     = var.node_max_size
      desired_size = var.node_desired_size
    }
  }

  tags = var.tags
}

################################################################################
# IRSA for the EBS CSI driver - the Redis PVC in modules/sample-apps depends
# on this addon to provision gp3 volumes.
################################################################################
module "ebs_csi_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.8"

  name = "${var.name}-ebs-csi"

  attach_ebs_csi_policy = true

  oidc_providers = {
    this = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }

  tags = var.tags
}
