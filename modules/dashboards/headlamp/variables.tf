variable "target" {
  description = "\"aws\" or \"local\" - same module code path for both, this only affects sizing."
  type        = string

  validation {
    condition     = contains(["aws", "local"], var.target)
    error_message = "target must be \"aws\" or \"local\"."
  }
}

variable "namespace" {
  type    = string
  default = "headlamp"
}

variable "chart_version" {
  description = "headlamp/headlamp chart version, pinned. Verified against the live Helm repo index."
  type        = string
  default     = "0.44.0"
}

variable "enable_ingress" {
  description = "Switch the Service from ClusterIP to LoadBalancer. Off by default - kubectl port-forward is the intended access path, LoadBalancer opts into idle LB charges on the aws target."
  type        = bool
  default     = false
}
