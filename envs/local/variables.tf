variable "target" {
  description = "Which target this env deploys. Fixed at \"local\" - this directory never configures an AWS provider."
  type        = string
  default     = "local"

  validation {
    condition     = var.target == "local"
    error_message = "envs/local only ever deploys target=\"local\". Use envs/aws for the AWS target."
  }
}

variable "kube_context" {
  description = "kubeconfig context to deploy into. Docker Desktop's Kubernetes, by default."
  type        = string
  default     = "docker-desktop"
}

variable "storage_class_name" {
  description = "StorageClass for the Redis PVC. Docker Desktop ships \"hostpath\" as its default StorageClass."
  type        = string
  default     = "hostpath"
}

variable "enable_chaos_workloads" {
  description = "Deploy the deliberately-broken demo-broken namespace (CrashLoopBackOff, ImagePullBackOff, unschedulable, and no-limits/:latest pods)."
  type        = bool
  default     = true
}

variable "enable_ingress" {
  description = "Switch dashboard Services from ClusterIP to LoadBalancer. Off by default - kubectl port-forward is the intended access path. (Docker Desktop does resolve LoadBalancer Services to localhost, but Radar's module rejects this outright given its hardcoded auth.mode=none.)"
  type        = bool
  default     = false
}
