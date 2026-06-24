variable "region" {
  description = "AWS region. Pinned to a region with good g5/g6 availability."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix applied to every named resource: EKS cluster, VPC, IAM roles, and default Project tag. Pick something short and lowercase (alphanumeric + dashes). Used directly as the EKS cluster name."
  type        = string
  default     = "ngf-demo"
}

variable "cluster_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.31"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.42.0.0/16"
}

# Node groups

variable "system_instance_type" {
  description = "Instance type for the system node group."
  type        = string
  default     = "t3.large"
}

variable "system_node_count" {
  description = "Desired size of the system node group."
  type        = number
  default     = 1
}

variable "gpu_instance_type" {
  description = "Instance type for the GPU node group."
  type        = string
  default     = "g6.xlarge"
}

variable "gpu_node_count" {
  description = "Desired size of the GPU node group."
  type        = number
  default     = 3
}

variable "gpu_az_suffix" {
  description = "AZ suffix for the GPU node group (e.g. 'a' resolves to us-west-2a)."
  type        = string
  default     = "a"
}

# Chart versions

variable "aws_lbc_version" {
  description = "AWS Load Balancer Controller helm chart version."
  type        = string
  default     = "1.10.0"
}

variable "external_dns_version" {
  description = "external-dns helm chart version."
  type        = string
  default     = "1.15.0"
}

variable "nvidia_device_plugin_version" {
  description = "NVIDIA k8s-device-plugin helm chart version."
  type        = string
  default     = "0.17.4"
}

variable "ngf_version" {
  description = "NGINX Gateway Fabric helm chart version. Pinned to a release that supports Inference Extension v1."
  type        = string
  default     = "2.6.0"
}

variable "prom_stack_version" {
  description = "kube-prometheus-stack helm chart version."
  type        = string
  default     = "65.0.0"
}
