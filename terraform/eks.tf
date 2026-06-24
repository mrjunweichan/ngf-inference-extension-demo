module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.24"

  cluster_name    = var.name_prefix
  cluster_version = var.cluster_version

  cluster_endpoint_public_access  = true
  cluster_endpoint_private_access = true

  enable_cluster_creator_admin_permissions = true

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  cluster_addons = {
    coredns                = {}
    eks-pod-identity-agent = {}
    kube-proxy             = {}
    vpc-cni                = {}
  }

  eks_managed_node_group_defaults = {
    capacity_type = "ON_DEMAND"
    
    iam_role_additional_policies = {
      ssm = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
    }
  }

  eks_managed_node_groups = {
    system = {
      name           = "system"
      instance_types = [var.system_instance_type]
      min_size       = 1
      max_size       = 3
      desired_size   = var.system_node_count

      labels = {
        workload = "system"
      }
    }

    gpu = {
      name           = "gpu"
      instance_types = [var.gpu_instance_type]
      subnet_ids     = local.gpu_subnet_ids

      min_size     = var.gpu_node_count
      max_size     = var.gpu_node_count
      desired_size = var.gpu_node_count

      # AL2023 NVIDIA: EKS-optimized GPU AMI
      ami_type = "AL2023_x86_64_NVIDIA"

      block_device_mappings = {
        xvda = {
          device_name = "/dev/xvda"
          ebs = {
            volume_size           = 100
            volume_type           = "gp3"
            iops                  = 3000
            throughput            = 125
            encrypted             = true
            delete_on_termination = true
          }
        }
      }

      labels = {
        workload                 = "gpu"
        "nvidia.com/gpu.present" = "true"
      }

      taints = {
        gpu = {
          key    = "nvidia.com/gpu"
          value  = "true"
          effect = "NO_SCHEDULE"
        }
      }
    }
  }
}