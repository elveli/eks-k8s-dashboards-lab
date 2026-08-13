locals {
  tags = {
    Project = "eks-k8s-dashboards-lab"
  }
}

module "eks_cluster" {
  source = "../../modules/eks-cluster"

  name   = var.cluster_name
  region = var.aws_region

  node_instance_types = var.node_instance_types
  node_min_size       = var.node_min_size
  node_max_size       = var.node_max_size
  node_desired_size   = var.node_desired_size

  tags = local.tags
}

# gp3 default StorageClass. Lives here (not inside modules/eks-cluster)
# because it needs the kubernetes provider, which itself depends on the
# cluster this same module creates - a module can't consume its own output
# as a provider config.
resource "kubernetes_storage_class_v1" "gp3" {
  metadata {
    name = "gp3"
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }

  storage_provisioner    = "ebs.csi.aws.com"
  reclaim_policy         = "Delete"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true

  parameters = {
    type = "gp3"
  }

  depends_on = [module.eks_cluster]
}

module "headlamp" {
  source = "../../modules/dashboards/headlamp"

  target         = var.target
  enable_ingress = var.enable_ingress
}

module "skooner" {
  source = "../../modules/dashboards/skooner"

  target         = var.target
  enable_ingress = var.enable_ingress
}

module "radar" {
  source = "../../modules/dashboards/radar"

  target         = var.target
  enable_ingress = var.enable_ingress
}

module "sample_apps" {
  source = "../../modules/sample-apps"

  target                 = var.target
  storage_class_name     = kubernetes_storage_class_v1.gp3.metadata[0].name
  enable_chaos_workloads = var.enable_chaos_workloads
}
