output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_region" {
  value = var.region
}

output "configure_kubectl" {
  description = "Run this after apply to point kubectl at the cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}

output "lbc_irsa_role_arn" {
  description = "IAM role ARN for the AWS Load Balancer Controller service account."
  value       = module.lbc_irsa.iam_role_arn
}

output "gpu_az" {
  description = "AZ the GPU node group is pinned to."
  value       = local.gpu_az
}
