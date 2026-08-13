variable "target" {
  description = "\"aws\" or \"local\" - same module code path for both."
  type        = string

  validation {
    condition     = contains(["aws", "local"], var.target)
    error_message = "target must be \"aws\" or \"local\"."
  }
}

variable "enable_ingress" {
  description = "Switch the Service from ClusterIP to LoadBalancer. Off by default - kubectl port-forward is the intended access path, LoadBalancer opts into idle LB charges on the aws target."
  type        = bool
  default     = false
}

# Not a variable: the vendored manifest (manifests/skooner/kubernetes-skooner.yaml)
# hardcodes "skooner" as a plain string in every document, so this has to match.
locals {
  namespace = "skooner"
}
