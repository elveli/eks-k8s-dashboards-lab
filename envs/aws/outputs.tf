output "cluster_name" {
  value = module.eks_cluster.cluster_name
}

output "kubeconfig_command" {
  description = "Run this to point kubectl at the lab cluster."
  value       = "aws eks update-kubeconfig --name ${module.eks_cluster.cluster_name} --region ${var.aws_region} --alias ${module.eks_cluster.cluster_name}"
}

output "vpc_id" {
  value = module.eks_cluster.vpc_id
}
