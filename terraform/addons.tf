# 1. AWS Load Balancer Controller
# Create NLB after NGF Gateway applied
resource "helm_release" "aws_lbc" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.aws_lbc_version

  values = [file("${path.module}/../helm-values/aws-lbc.yaml")]

  set = [
    {
      name  = "clusterName"
      value = module.eks.cluster_name
    },
    {
      name  = "region"
      value = var.region
    },
    {
      name  = "vpcId"
      value = module.vpc.vpc_id
    },
    {
      name  = "serviceAccount.create"
      value = "true"
    },
    {
      name  = "serviceAccount.name"
      value = "aws-load-balancer-controller"
    },
    {
      name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
      value = module.lbc_irsa.iam_role_arn
    },
  ]

  depends_on = [module.eks]
}

# 2. NVIDIA device plugin
# Register nvidia.com/gpu capacity on GPU nodes to schedule vLLM
# Drivers baked into the EKS-optimized GPU AMI
resource "helm_release" "nvidia_device_plugin" {
  name       = "nvidia-device-plugin"
  namespace  = "kube-system"
  repository = "https://nvidia.github.io/k8s-device-plugin"
  chart      = "nvidia-device-plugin"
  version    = var.nvidia_device_plugin_version

  values = [file("${path.module}/../helm-values/nvidia-device-plugin.yaml")]

  depends_on = [module.eks]
}

# 3. Gateway API CRDs
# NGF has compatible Gateway API standard CRDs pinned to NGF release tag
resource "null_resource" "gateway_api_crds" {
  triggers = {
    version = var.ngf_version
    cluster = module.eks.cluster_name
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}
      kubectl kustomize "https://github.com/nginx/nginx-gateway-fabric/config/crd/gateway-api/standard?ref=v${var.ngf_version}" | kubectl apply -f -
    EOT
  }

  depends_on = [module.eks]
}

# 4. Gateway API Inference Extension CRDs (NGF-bundled)
resource "null_resource" "inference_extension_crds" {
  triggers = {
    version = var.ngf_version
    cluster = module.eks.cluster_name
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}
      kubectl kustomize "https://github.com/nginx/nginx-gateway-fabric/config/crd/inference-extension/?ref=v${var.ngf_version}" | kubectl apply -f -
    EOT
  }

  depends_on = [null_resource.gateway_api_crds]
}

# 5. NGINX Gateway Fabric
# Gateway controller. Separate NS
resource "helm_release" "ngf" {
  name             = "ngf"
  namespace        = "nginx-gateway"
  create_namespace = true
  repository       = "oci://ghcr.io/nginx/charts"
  chart            = "nginx-gateway-fabric"
  version          = var.ngf_version

  values = [file("${path.module}/../helm-values/ngf.yaml")]

  depends_on = [
    null_resource.gateway_api_crds,
    helm_release.aws_lbc,
  ]
}

# 6. kube-prometheus-stack
# Prometheus Operator, Prometheus, Grafana, node-exporter, kube-state-metrics
resource "helm_release" "monitoring" {
  name             = "kube-prometheus-stack"
  namespace        = "monitoring"
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.prom_stack_version

  values = [file("${path.module}/../helm-values/kube-prometheus-stack.yaml")]

  depends_on = [module.eks]
}
