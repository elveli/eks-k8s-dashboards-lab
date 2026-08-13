variable "target" {
  description = "\"aws\" or \"local\" - same module code path for both."
  type        = string

  validation {
    condition     = contains(["aws", "local"], var.target)
    error_message = "target must be \"aws\" or \"local\"."
  }
}

variable "namespace" {
  type    = string
  default = "radar"
}

variable "chart_version" {
  description = "skyhook/radar chart version, pinned. Verified against the live Helm repo index."
  type        = string
  default     = "1.10.0"
}

variable "enable_ingress" {
  description = "Switch the Service from ClusterIP to LoadBalancer. Off by default and enforced: this module always deploys Radar with auth.mode=none, which is only safe behind localhost port-forward."
  type        = bool
  default     = false

  validation {
    # This module hardcodes auth.mode = "none" below (no variable exposes it
    # yet) - an unauthenticated cluster-admin API on a public LoadBalancer
    # would be a real vulnerability, not a hypothetical one, so this is a
    # hard stop rather than just a comment.
    condition     = var.enable_ingress == false
    error_message = "enable_ingress=true is blocked for Radar while this module hardcodes auth.mode=\"none\" (see main.tf). Add an auth.mode variable, set it to \"oidc\" or \"proxy\", then revisit this."
  }
}
