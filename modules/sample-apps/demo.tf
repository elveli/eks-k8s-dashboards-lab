################################################################################
# podinfo backend + frontend - real service-to-service edge for Radar's
# topology view. Manifests mirror stefanprodan/podinfo's own
# deploy/webapp/{frontend,backend} reference example (frontend calls backend
# via --backend-url=http://backend:9898/echo), adapted to this namespace.
################################################################################
locals {
  podinfo_backend_labels = merge(local.common_labels, {
    "app.kubernetes.io/name"      = "backend"
    "app.kubernetes.io/component" = "podinfo-backend"
  })
  podinfo_frontend_labels = merge(local.common_labels, {
    "app.kubernetes.io/name"      = "frontend"
    "app.kubernetes.io/component" = "podinfo-frontend"
  })
}

resource "kubernetes_deployment_v1" "podinfo_backend" {
  metadata {
    name      = "backend"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = local.podinfo_backend_labels
  }

  spec {
    replicas = 1

    selector {
      match_labels = { "app.kubernetes.io/name" = "backend" }
    }

    template {
      metadata {
        labels = local.podinfo_backend_labels
      }

      spec {
        container {
          name  = "backend"
          image = "ghcr.io/stefanprodan/podinfo:6.14.1"

          command = [
            "./podinfo",
            "--port=9898",
            "--port-metrics=9797",
            "--grpc-port=9999",
            "--grpc-service-name=backend",
            "--level=info",
          ]

          port {
            name           = "http"
            container_port = 9898
          }
          port {
            name           = "http-metrics"
            container_port = 9797
          }

          resources {
            requests = local.podinfo_requests
            limits   = local.podinfo_limits
          }

          liveness_probe {
            http_get {
              path = "/healthz"
              port = 9898
            }
            initial_delay_seconds = 5
            timeout_seconds       = 5
          }
          readiness_probe {
            http_get {
              path = "/readyz"
              port = 9898
            }
            initial_delay_seconds = 5
            timeout_seconds       = 5
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "podinfo_backend" {
  metadata {
    name      = "backend"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = local.podinfo_backend_labels
  }

  spec {
    selector = { "app.kubernetes.io/name" = "backend" }

    port {
      name        = "http"
      port        = 9898
      target_port = 9898
    }
  }
}

resource "kubernetes_deployment_v1" "podinfo_frontend" {
  metadata {
    name      = "frontend"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = local.podinfo_frontend_labels
  }

  spec {
    # Managed by the HPA below after creation; this is only the starting point.
    replicas = local.frontend_min_replicas

    selector {
      match_labels = { "app.kubernetes.io/name" = "frontend" }
    }

    template {
      metadata {
        labels = local.podinfo_frontend_labels
      }

      spec {
        container {
          name  = "frontend"
          image = "ghcr.io/stefanprodan/podinfo:6.14.1"

          command = [
            "./podinfo",
            "--port=9898",
            "--port-metrics=9797",
            "--level=info",
            "--backend-url=http://backend:9898/echo",
          ]

          port {
            name           = "http"
            container_port = 9898
          }
          port {
            name           = "http-metrics"
            container_port = 9797
          }

          resources {
            requests = local.podinfo_requests
            limits   = local.podinfo_limits
          }

          liveness_probe {
            http_get {
              path = "/healthz"
              port = 9898
            }
            initial_delay_seconds = 5
            timeout_seconds       = 5
          }
          readiness_probe {
            http_get {
              path = "/readyz"
              port = 9898
            }
            initial_delay_seconds = 5
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [spec[0].replicas]
  }
}

resource "kubernetes_service_v1" "podinfo_frontend" {
  metadata {
    name      = "frontend"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = local.podinfo_frontend_labels
  }

  spec {
    selector = { "app.kubernetes.io/name" = "frontend" }

    port {
      name        = "http"
      port        = 9898
      target_port = 9898
    }
  }
}

resource "kubernetes_horizontal_pod_autoscaler_v2" "podinfo_frontend" {
  metadata {
    name      = "frontend"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = local.podinfo_frontend_labels
  }

  spec {
    min_replicas = local.frontend_min_replicas
    max_replicas = local.frontend_max_replicas

    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = kubernetes_deployment_v1.podinfo_frontend.metadata[0].name
    }

    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = 50
        }
      }
    }
  }
}

################################################################################
# Load generator - keeps the frontend's CPU busy enough for the HPA above to
# actually move replica counts, so Radar/Headlamp/Skooner have something to
# show scaling.
################################################################################
resource "kubernetes_deployment_v1" "load_generator" {
  metadata {
    name      = "load-generator"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "load-generator" })
  }

  spec {
    replicas = 1

    selector {
      match_labels = { "app.kubernetes.io/name" = "load-generator" }
    }

    template {
      metadata {
        labels = merge(local.common_labels, { "app.kubernetes.io/name" = "load-generator" })
      }

      spec {
        container {
          name    = "load-generator"
          image   = "busybox:1.36"
          command = ["sh", "-c"]
          args = [
            <<-EOT
            for i in $(seq 1 10); do
              (while true; do wget -q -O- http://frontend:9898/ >/dev/null 2>&1; done) &
            done
            wait
            EOT
          ]

          resources {
            requests = local.load_generator_requests
            limits   = local.load_generator_limits
          }
        }
      }
    }
  }
}

################################################################################
# Redis StatefulSet + PVC - exercises the dashboards' Storage views.
################################################################################
resource "kubernetes_service_v1" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "redis" })
  }

  spec {
    cluster_ip = "None"
    selector   = { "app.kubernetes.io/name" = "redis" }

    port {
      name        = "redis"
      port        = 6379
      target_port = 6379
    }
  }
}

# A plain kubernetes_persistent_volume_claim_v1, not a StatefulSet
# volume_claim_template. Terraform doesn't track volume_claim_template-derived
# PVCs as managed resources at all, so it can't order or wait on their
# deletion - `terraform destroy` deletes the StatefulSet and namespace, but
# neither of those synchronously waits for the PVC's underlying cloud disk to
# actually finish deleting before Terraform moves on to tear down the node
# group / cluster (which kills the EBS CSI controller mid-deletion). That
# raced in practice: an EBS volume was orphaned (and billable) after a real
# `make destroy ENV=aws` run. An explicit PVC resource makes Terraform track
# and wait on its own delete lifecycle, in the correct dependency order
# relative to modules/eks-cluster - fixing the race. Since redis always runs
# a single replica here, giving up per-replica auto-provisioned PVCs (the
# only thing volume_claim_template buys over a plain PVC) costs nothing.
resource "kubernetes_persistent_volume_claim_v1" "redis_data" {
  metadata {
    name      = "redis-data"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "redis" })
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = var.storage_class_name

    resources {
      requests = {
        storage = local.redis_pvc_size
      }
    }
  }

  wait_until_bound = false
}

resource "kubernetes_stateful_set_v1" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace_v1.demo.metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "redis" })
  }

  spec {
    service_name = kubernetes_service_v1.redis.metadata[0].name
    replicas     = 1

    selector {
      match_labels = { "app.kubernetes.io/name" = "redis" }
    }

    template {
      metadata {
        labels = merge(local.common_labels, { "app.kubernetes.io/name" = "redis" })
      }

      spec {
        container {
          name  = "redis"
          image = "redis:7.4.10-alpine"

          port {
            name           = "redis"
            container_port = 6379
          }

          resources {
            requests = local.redis_requests
            limits   = local.redis_limits
          }

          volume_mount {
            name       = "data"
            mount_path = "/data"
          }
        }

        volume {
          name = "data"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim_v1.redis_data.metadata[0].name
          }
        }
      }
    }
  }
}
