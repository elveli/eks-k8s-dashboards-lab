################################################################################
# Batch workloads - populate event timelines (CronJob history + a one-shot Job).
################################################################################

resource "kubernetes_cron_job_v1" "heartbeat" {
  metadata {
    name      = "heartbeat"
    namespace = kubernetes_namespace_v1.demo_batch.metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "heartbeat" })
  }

  spec {
    schedule                      = "*/2 * * * *"
    concurrency_policy            = "Forbid"
    successful_jobs_history_limit = 5
    failed_jobs_history_limit     = 5

    job_template {
      metadata {
        labels = merge(local.common_labels, { "app.kubernetes.io/name" = "heartbeat" })
      }

      spec {
        template {
          metadata {
            labels = merge(local.common_labels, { "app.kubernetes.io/name" = "heartbeat" })
          }

          spec {
            restart_policy = "OnFailure"

            container {
              name    = "heartbeat"
              image   = "busybox:1.36"
              command = ["sh", "-c", "echo \"heartbeat at $(date -u +%Y-%m-%dT%H:%M:%SZ)\""]

              resources {
                requests = { cpu = "10m", memory = "16Mi" }
                limits   = { cpu = "50m", memory = "32Mi" }
              }
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_job_v1" "one_shot_task" {
  metadata {
    name      = "one-shot-task"
    namespace = kubernetes_namespace_v1.demo_batch.metadata[0].name
    labels    = merge(local.common_labels, { "app.kubernetes.io/name" = "one-shot-task" })
  }

  spec {
    backoff_limit = 2

    template {
      metadata {
        labels = merge(local.common_labels, { "app.kubernetes.io/name" = "one-shot-task" })
      }

      spec {
        restart_policy = "Never"

        container {
          name    = "one-shot-task"
          image   = "busybox:1.36"
          command = ["sh", "-c", "echo one-shot task running; sleep 5; echo done"]

          resources {
            requests = { cpu = "10m", memory = "16Mi" }
            limits   = { cpu = "50m", memory = "32Mi" }
          }
        }
      }
    }
  }

  wait_for_completion = false
}
