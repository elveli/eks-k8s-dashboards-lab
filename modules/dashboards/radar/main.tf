resource "kubernetes_namespace_v1" "radar" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of"    = "eks-k8s-dashboards-lab"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# Radar's chart ships a deliberately scoped, mostly-read-only ClusterRole
# rather than a single cluster-admin toggle (see values.yaml's `rbac` block -
# it's granular by design: helm/secrets/podExec/portForward/CRD groups are
# each opt-in). This lab's RBAC-scope decision was cluster-admin across all
# three dashboards, so - same as Headlamp's chart default and Skooner's
# vendored manifest - Radar's ServiceAccount gets an additional binding to
# cluster-admin on top of the chart's own (now redundant but harmless) role.
resource "helm_release" "radar" {
  name             = "radar"
  namespace        = kubernetes_namespace_v1.radar.metadata[0].name
  repository       = "https://skyhook-io.github.io/helm-charts"
  chart            = "radar"
  version          = var.chart_version
  create_namespace = false

  values = [
    yamlencode({
      fullnameOverride = "radar"

      replicaCount = 1

      rbac = {
        create   = true
        viewRBAC = true
      }

      service = {
        type = var.enable_ingress ? "LoadBalancer" : "ClusterIP"
        port = 9280
      }

      auth = {
        # Safe ONLY because this lab exposes Radar exclusively via
        # `kubectl port-forward` bound to localhost by default (see
        # scripts/port-forward-radar.sh and README). If enable_ingress ever
        # goes true for Radar, this must move to auth.mode = "oidc" or
        # "proxy" first.
        mode = "none"
      }

      mcp = {
        enabled = true
      }
    })
  ]
}

resource "kubernetes_cluster_role_binding_v1" "radar_cluster_admin" {
  metadata {
    name = "radar-cluster-admin"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }

  subject {
    kind      = "ServiceAccount"
    name      = "radar"
    namespace = kubernetes_namespace_v1.radar.metadata[0].name
  }

  depends_on = [helm_release.radar]
}
