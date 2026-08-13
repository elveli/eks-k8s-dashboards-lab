variable "chart_version" {
  description = "metrics-server chart version, pinned. Verified against the live Helm repo index."
  type        = string
  default     = "3.13.1"
}
