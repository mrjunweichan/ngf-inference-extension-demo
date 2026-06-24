# Copy to terraform.tfvars and edit. terraform.tfvars is gitignored.

# Prefix applied to every named resource.
name_prefix = "ngf-demo"

region          = "us-east-1"
cluster_version = "1.31"

# Pin GPU nodes to a specific AZ.
gpu_az_suffix     = ""
gpu_instance_type = "g6.xlarge"

