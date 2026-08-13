resource "kubernetes_namespace_v1" "demo" {
  metadata {
    name   = "demo"
    labels = local.common_labels
  }
}

resource "kubernetes_namespace_v1" "demo_broken" {
  count = var.enable_chaos_workloads ? 1 : 0

  metadata {
    name   = "demo-broken"
    labels = local.common_labels
  }
}

resource "kubernetes_namespace_v1" "demo_batch" {
  metadata {
    name   = "demo-batch"
    labels = local.common_labels
  }
}
