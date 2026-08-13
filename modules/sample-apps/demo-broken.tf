################################################################################
# Deliberately broken workloads - gated behind var.enable_chaos_workloads.
# Each one exists to light up a specific dashboard signal.
################################################################################

resource "kubernetes_pod_v1" "crashloop" {
  count = var.enable_chaos_workloads ? 1 : 0

  metadata {
    name      = "crashloop-demo"
    namespace = kubernetes_namespace_v1.demo_broken[0].metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "crashloop-demo" })
  }

  spec {
    restart_policy = "Always"

    container {
      name    = "crashloop"
      image   = "busybox:1.36"
      command = ["sh", "-c", "echo crashing on purpose; sleep 5; exit 1"]

      resources {
        requests = { cpu = "10m", memory = "16Mi" }
        limits   = { cpu = "50m", memory = "32Mi" }
      }
    }
  }
}

resource "kubernetes_pod_v1" "imagepull_backoff" {
  count = var.enable_chaos_workloads ? 1 : 0

  metadata {
    name      = "imagepull-demo"
    namespace = kubernetes_namespace_v1.demo_broken[0].metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "imagepull-demo" })
  }

  # The provider waits for spec.target_state (default ["Running"]) before
  # treating pod creation as done. This pod is designed to never leave
  # ImagePullBackOff, so its phase stays Pending forever - without this
  # override the provider polls until its own timeout and every apply
  # reports a (misleading) client-rate-limiter error, even though the pod
  # itself is created correctly.
  target_state = ["Pending"]

  spec {
    container {
      name  = "imagepull"
      image = "nginx:this-tag-does-not-exist-v9999"

      resources {
        requests = { cpu = "10m", memory = "16Mi" }
        limits   = { cpu = "50m", memory = "32Mi" }
      }
    }
  }
}

resource "kubernetes_pod_v1" "unschedulable" {
  count = var.enable_chaos_workloads ? 1 : 0

  metadata {
    name      = "unschedulable-demo"
    namespace = kubernetes_namespace_v1.demo_broken[0].metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "unschedulable-demo" })
  }

  # See the comment on kubernetes_pod_v1.imagepull_backoff above - this pod
  # is designed to never be scheduled, so it never reaches target_state's
  # default of Running.
  target_state = ["Pending"]

  spec {
    container {
      name  = "unschedulable"
      image = "busybox:1.36"

      # 64 full CPU cores - unsatisfiable on both a Docker Desktop VM and a
      # t3.medium node, so this stays Pending indefinitely.
      resources {
        requests = { cpu = "64", memory = "16Mi" }
      }
    }
  }
}

# No resource limits and a floating `:latest` tag - both are exactly what
# Radar's cluster audit is meant to flag. Deliberately not given the
# app.kubernetes.io/* labels the rest of this lab uses, either.
resource "kubernetes_pod_v1" "no_limits_latest" {
  count = var.enable_chaos_workloads ? 1 : 0

  metadata {
    name      = "latest-no-limits-demo"
    namespace = kubernetes_namespace_v1.demo_broken[0].metadata[0].name
  }

  spec {
    container {
      name  = "no-limits"
      image = "nginx:latest"
    }
  }
}
