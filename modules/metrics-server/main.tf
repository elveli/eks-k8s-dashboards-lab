# Local-target only. The aws target gets metrics-server as an EKS-managed
# addon instead (see modules/eks-cluster/main.tf) - EKS's addon is already
# configured correctly for its own networking. This Helm-based install is
# needed on Docker Desktop / kind because their kubelets serve self-signed
# certs that don't validate normally, hence --kubelet-insecure-tls.
#
# Without this, the HPA in modules/sample-apps (kubernetes_horizontal_pod_autoscaler_v2
# on the podinfo frontend) has no CPU metrics source and can never scale -
# its target shows "cpu: <unknown>/50%" indefinitely.
resource "helm_release" "metrics_server" {
  name             = "metrics-server"
  namespace        = "kube-system"
  repository       = "https://kubernetes-sigs.github.io/metrics-server/"
  chart            = "metrics-server"
  version          = var.chart_version
  create_namespace = false

  values = [
    yamlencode({
      args = ["--kubelet-insecure-tls"]

      resources = {
        requests = {
          cpu    = "25m"
          memory = "32Mi"
        }
        limits = {
          cpu    = "100m"
          memory = "128Mi"
        }
      }
    })
  ]
}
