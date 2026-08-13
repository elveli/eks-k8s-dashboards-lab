variable "name" {
  description = "Name prefix for the cluster and its VPC."
  type        = string
  default     = "dashlab"
}

variable "region" {
  description = "AWS region the cluster is created in (passed through for the kubeconfig_command output)."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS control plane version. Pinned to the current AWS default (verified via `aws eks describe-cluster-versions`)."
  type        = string
  default     = "1.36"
}

variable "vpc_cidr" {
  description = "CIDR block for the lab VPC."
  type        = string
  default     = "10.42.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across. 2 is enough for a lab and keeps the single NAT gateway's blast radius (and subnet count) small."
  type        = number
  default     = 2
}

variable "node_instance_types" {
  description = <<-EOT
    EC2 instance types for the managed node group. Fixed at x86_64 (t3.medium),
    NOT Graviton/arm64: verified that Skooner's published image
    (ghcr.io/skooner-k8s/skooner) is amd64-only, so a Graviton-only node group
    would leave Skooner unschedulable.
  EOT
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_capacity_type" {
  description = "SPOT or ON_DEMAND capacity for the managed node group."
  type        = string
  default     = "SPOT"
}

variable "node_min_size" {
  type    = number
  default = 1
}

variable "node_max_size" {
  type    = number
  default = 4
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "tags" {
  description = "Tags applied to all AWS resources created by this module."
  type        = map(string)
  default     = {}
}
