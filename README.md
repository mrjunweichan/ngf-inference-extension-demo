# Gateway API Inference Extension on NGINX Gateway Fabric

A working demo of inference-aware routing for LLM workloads, built on the [Gateway API Inference Extension](https://gateway-api-inference-extension.sigs.k8s.io/) running on [NGINX Gateway Fabric](https://docs.nginx.com/nginx-gateway-fabric/). It runs on EKS with vLLM serving Llama 3.1 8B Instruct across three GPU nodes.

The demo puts two routes in front of the same three vLLM pods:

- `/plain` sends traffic through a standard Kubernetes Service (round-robin).
- `/smart` routes through an InferencePool and the Endpoint Picker (EPP), which reads live vLLM metrics and picks the best pod per request.

k6 drives load against both paths and Grafana shows the difference.

## How it works

A normal load balancer routes on connection-level signals. It can't see what's happening inside a model server, so under load it sends requests to pods that are already saturated. The Inference Extension adds an Endpoint Picker that scrapes each vLLM pod's `/metrics` and scores endpoints on queue depth and KV cache utilization. NGF then forwards each request to the pod best able to serve it. The EPP is a side consult, not an inline proxy hop: NGF asks it which endpoint to use, then forwards to that endpoint directly.

## Architecture

- EKS cluster in us-east-1: one system node (t3.large) and three GPU nodes (g6.xlarge, NVIDIA L4)
- NGINX Gateway Fabric as the Gateway API implementation, fronted by an AWS NLB
- vLLM (three replicas) serving Llama 3.1 8B Instruct
- Endpoint Picker and InferencePool for the `/smart` path
- kube-prometheus-stack and Grafana for metrics
- Open WebUI as a chat frontend
- k6 for load generation

## Prerequisites

Tools:

- Terraform 1.6 or newer
- AWS CLI, configured with credentials for the target account
- kubectl

AWS account:

- **This runs real, paid infrastructure.** Three g6.xlarge GPU instances, an EKS control plane, an NLB, and a NAT gateway. Expect a few dollars an hour while it's up, dominated by the GPU instances. Tear it down when you're done.
- **GPU quota.** New accounts default to zero vCPUs for G-type instances. Request an increase for "Running On-Demand G and VT instances" under Service Quotas in us-east-1 before applying, or the GPU node group won't scale.

Model access:

- Llama 3.1 8B Instruct is a gated model. Request access on its [Hugging Face page](https://huggingface.co/meta-llama/Llama-3.1-8B-Instruct), then create a token with read access. You'll pass it as `HF_TOKEN` during deploy.

## Deploy

### 1. Infrastructure

```sh
cd terraform/
cp example.tfvars terraform.tfvars   # all values have defaults; edit if you want
terraform init
terraform plan
terraform apply
```

Point kubectl at the new cluster (the exact command is printed in the Terraform output):

```sh
aws eks update-kubeconfig --region us-east-1 --name ngf-demo
```

### 2. Model serving and monitoring

```sh
export HF_TOKEN=hf_your_token_here

kubectl apply -f manifests/base/00-namespace.yaml
kubectl create secret generic hf-token --from-literal=HF_TOKEN=$HF_TOKEN -n inference

kubectl apply -f manifests/base/10-vllm.yaml
# Wait for all three vllm pods to reach Running and Ready.
# The model downloads on first start, so this takes a few minutes.
kubectl get pods -n inference -w

kubectl apply -f manifests/base/11-vllm-servicemonitor.yaml
kubectl apply -f manifests/base/12-grafana-dashboard.yaml
```

Confirm Prometheus is scraping vLLM:

```sh
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090
# Open localhost:9090, then Status > Targets and look for the vllm job.
```

### 3. Gateway and routes

```sh
kubectl apply -f manifests/base/29-nginxproxy.yaml
kubectl apply -f manifests/base/30-gateway.yaml
# Wait for NGF to provision the data plane and NLB.
kubectl get gateway ngf-gateway -n inference \
  -o jsonpath='{.status.conditions[?(@.type=="Programmed")]}'
# Look for Programmed = True and an address in status.

kubectl apply -f manifests/base/20-open-webui.yaml
kubectl apply -f manifests/base/40-httproute-chatbot.yaml
kubectl apply -f manifests/base/41-httproute-plain.yaml
```

The `/plain` path is now live.

### 4. Smart routing

```sh
kubectl apply -f manifests/smart/
# Applies the EPP service account and RBAC, its config, the EPP deployment,
# the InferencePool, the /smart HTTPRoute, and the EPP ServiceMonitor.
```

### 5. Load tests

```sh
kubectl apply -f manifests/k6/60-k6-script-configmap.yaml
kubectl apply -f manifests/k6/61-k6-job-plain.yaml   # load against /plain
kubectl apply -f manifests/k6/62-k6-job-smart.yaml   # load against /smart
```

Watch the comparison in Grafana:

```sh
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
# Open localhost:3000. The admin password is set in helm-values/kube-prometheus-stack.yaml.
```

## Teardown

Order matters. The NLB and other cloud resources created by Kubernetes controllers have to be removed before Terraform destroys the cluster, or `terraform destroy` hangs.

```sh
# 1. Delete the Gateway so NGF removes the NLB.
kubectl delete gateway ngf-gateway -n inference

# 2. Wait for the Service (and its NLB) to disappear.
while kubectl get svc ngf-gateway-nginx -n inference >/dev/null 2>&1; do
  echo "waiting for NLB cleanup..."; sleep 5
done

# 3. Delete the namespace to clear the remaining in-cluster resources.
kubectl delete namespace inference

# 4. Confirm the NLB and its security group are gone.
aws elbv2 describe-load-balancers \
  --query 'LoadBalancers[].LoadBalancerName' --output text

aws ec2 describe-security-groups \
  --filters "Name=tag:elbv2.k8s.aws/cluster,Values=ngf-demo" \
  --query 'SecurityGroups[].[GroupId,GroupName]' --output table

# 5. Destroy the rest.
cd terraform/
terraform destroy
```

If you changed `name_prefix` in `terraform.tfvars`, use that value in step 4 instead of `ngf-demo`.

## Repository layout

```
terraform/        EKS cluster, VPC, IAM, and addons (NGF, AWS LBC, NVIDIA plugin, monitoring)
helm-values/      Values for the Helm releases Terraform installs
manifests/
  base/           Foundations applied before the demo: namespace, vLLM,
                  monitoring, Open WebUI, Gateway, and the /plain route
  smart/          The Inference Extension overlay: EPP, InferencePool, /smart route
  k6/             Load test config and jobs
```

## References

- [Gateway API Inference Extension](https://gateway-api-inference-extension.sigs.k8s.io/) (sig-network)
- [NGINX Gateway Fabric](https://docs.nginx.com/nginx-gateway-fabric/)
- [Reference stack by Leon Seng](https://github.com/leonseng/ngf-agentic-reference-stack)