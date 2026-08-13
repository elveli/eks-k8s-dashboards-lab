variable "target" {
  description = "Which target this env deploys. Fixed at \"aws\" - this directory never configures the AWS provider away."
  type        = string
  default     = "aws"

  validation {
    condition     = var.target == "aws"
    error_message = "envs/aws only ever deploys target=\"aws\". Use envs/local for the local target."
  }
}

variable "aws_region" {
  description = "AWS region for the cluster and its VPC."
  type        = string
  default     = "us-west-2"
}

variable "cluster_name" {
  description = "Name prefix for the EKS cluster, its VPC, and related IAM resources."
  type        = string
  default     = "dashlab"
}

variable "node_instance_types" {
  description = "EC2 instance types for the managed node group. Kept x86_64 - see modules/eks-cluster/variables.tf for why Graviton isn't used."
  type        = list(string)
  default     = ["t3.medium"]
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

variable "enable_chaos_workloads" {
  description = "Deploy the deliberately-broken demo-broken namespace (CrashLoopBackOff, ImagePullBackOff, unschedulable, and no-limits/:latest pods)."
  type        = bool
  default     = true
}

variable "enable_ingress" {
  description = "Expose dashboards via LoadBalancer Ingress instead of requiring kubectl port-forward. Off by default to avoid idle ALB/NLB charges."
  type        = bool
  default     = false
}
