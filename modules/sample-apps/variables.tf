variable "target" {
  description = "\"aws\" or \"local\" - identical resource definitions either way, this only scales replica counts / requests / PVC size."
  type        = string

  validation {
    condition     = contains(["aws", "local"], var.target)
    error_message = "target must be \"aws\" or \"local\"."
  }
}

variable "storage_class_name" {
  description = "StorageClass for the Redis PVC - \"gp3\" on aws, \"hostpath\" (Docker Desktop's built-in default) on local."
  type        = string
}

variable "enable_chaos_workloads" {
  description = "Deploy the demo-broken namespace (CrashLoopBackOff, ImagePullBackOff, unschedulable, and no-limits/:latest pods)."
  type        = bool
  default     = true
}
