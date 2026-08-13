# RBAC scope: cluster-admin, bound to skooner-sa inside the vendored manifest
# itself (see manifests/skooner/kubernetes-skooner.yaml and SOURCE.md).
resource "kubernetes_namespace_v1" "skooner" {
  metadata {
    name = local.namespace
    labels = {
      "app.kubernetes.io/part-of"    = "eks-k8s-dashboards-lab"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

data "kubectl_file_documents" "skooner" {
  content = file("${path.module}/../../../manifests/skooner/kubernetes-skooner.yaml")
}

resource "kubectl_manifest" "skooner" {
  for_each = data.kubectl_file_documents.skooner.manifests

  yaml_body = each.value

  depends_on = [kubernetes_namespace_v1.skooner]
}

# Not vendored (unlike the Deployment/ServiceAccount/ClusterRoleBinding
# above) because its type needs to vary with var.enable_ingress - see
# manifests/skooner/SOURCE.md.
resource "kubernetes_service_v1" "skooner" {
  metadata {
    name      = "skooner"
    namespace = kubernetes_namespace_v1.skooner.metadata[0].name
    labels = {
      "app.kubernetes.io/name"    = "skooner"
      "app.kubernetes.io/part-of" = "eks-k8s-dashboards-lab"
    }
  }

  spec {
    type     = var.enable_ingress ? "LoadBalancer" : "ClusterIP"
    selector = { "k8s-app" = "skooner" }

    port {
      port        = 80
      target_port = 4654
    }
  }
}
