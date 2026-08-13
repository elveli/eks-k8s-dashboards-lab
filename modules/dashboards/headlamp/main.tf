resource "kubernetes_namespace_v1" "headlamp" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of"    = "eks-k8s-dashboards-lab"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# RBAC scope: cluster-admin (chart default: clusterRoleBinding.clusterRoleName
# = cluster-admin). Set explicitly here rather than left implicit, since this
# is a deliberate lab-wide choice, not an accident of chart defaults.
resource "helm_release" "headlamp" {
  name             = "headlamp"
  namespace        = kubernetes_namespace_v1.headlamp.metadata[0].name
  repository       = "https://kubernetes-sigs.github.io/headlamp/"
  chart            = "headlamp"
  version          = var.chart_version
  create_namespace = false

  values = [
    yamlencode({
      fullnameOverride = "headlamp"

      replicaCount = 1

      clusterRoleBinding = {
        create          = true
        clusterRoleName = "cluster-admin"
      }

      service = {
        type = var.enable_ingress ? "LoadBalancer" : "ClusterIP"
        port = 80
      }

      resources = {
        requests = {
          cpu    = "50m"
          memory = "64Mi"
        }
        limits = {
          cpu    = "250m"
          memory = "256Mi"
        }
      }
    })
  ]
}
