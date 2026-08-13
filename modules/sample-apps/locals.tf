locals {
  is_local = var.target == "local"

  common_labels = {
    "app.kubernetes.io/part-of"    = "eks-k8s-dashboards-lab"
    "app.kubernetes.io/managed-by" = "terraform"
  }

  # podinfo frontend/backend
  podinfo_requests      = local.is_local ? { cpu = "25m", memory = "32Mi" } : { cpu = "100m", memory = "32Mi" }
  podinfo_limits        = local.is_local ? { cpu = "250m", memory = "128Mi" } : { cpu = "500m", memory = "128Mi" }
  frontend_min_replicas = local.is_local ? 1 : 2
  frontend_max_replicas = local.is_local ? 3 : 6

  # load generator
  load_generator_requests = { cpu = "10m", memory = "16Mi" }
  load_generator_limits   = { cpu = "50m", memory = "32Mi" }

  # redis
  redis_requests = local.is_local ? { cpu = "25m", memory = "32Mi" } : { cpu = "50m", memory = "128Mi" }
  redis_limits   = local.is_local ? { cpu = "100m", memory = "128Mi" } : { cpu = "200m", memory = "256Mi" }
  redis_pvc_size = local.is_local ? "512Mi" : "1Gi"
}
