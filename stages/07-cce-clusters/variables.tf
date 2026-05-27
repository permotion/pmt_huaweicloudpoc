variable "org" {
  description = "Organization short name."
  type        = string
  default     = "acme"
}

variable "region" {
  description = "Huawei Cloud region code."
  type        = string
}

variable "owner" {
  description = "Responsible team."
  type        = string
}

variable "cost_center" {
  description = "Cost center code."
  type        = string
}

variable "huaweicloud_access_key" {
  description = "Huawei Cloud AK for Terraform runner."
  type        = string
  sensitive   = true
}

variable "huaweicloud_secret_key" {
  description = "Huawei Cloud SK for Terraform runner."
  type        = string
  sensitive   = true
}

variable "remote_state_bucket" {
  description = "OBS bucket used for Terraform remote state (S3 compatible backend)."
  type        = string
}

variable "remote_state_region" {
  description = "Region string used by Terraform S3 backend (often a placeholder like us-east-1)."
  type        = string
  default     = "us-east-1"
}

variable "remote_state_endpoint" {
  description = "OBS S3-compatible endpoint URL."
  type        = string
}

variable "network_state_key" {
  description = "Object key for the Network stage remote state."
  type        = string
}

variable "cce_subnets_state_key" {
  description = "Object key for the 06-cce-subnets remote state (same OBS bucket as network). Must match the backend key used when applying that stage (e.g. cce-subnets/eu/dev/terraform.tfstate)."
  type        = string
}

variable "cce_cluster_domains" {
  description = "Logical network domains to create CCE clusters for. Subnets come from 06 when segments exist for that domain; otherwise fallback to the principal subnet from 03-network."
  type        = list(string)
  default     = ["eu-prod", "eu-dev"]
}

variable "cluster_flavor_id" {
  description = "CCE control plane flavor id."
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version for CCE clusters."
  type        = string
}

variable "node_pool_flavor_id" {
  description = "ECS flavor id for worker nodes (shared across clusters for MVP)."
  type        = string
}

variable "node_pool_flavor_overrides" {
  description = <<-EOT
    Optional flavor per node pool while keeping node_pool_flavor_id as the default.
    Keys must match "<domain>/<segment>" (for example "eu-dev/cce-101a").
    Use during rolling upgrades: Huawei CCE does not allow in-place flavor_id changes,
    so replace one pool at a time with -replace while other pools keep the old flavor in config.
  EOT
  type        = map(string)
  default     = {}
}

variable "node_pool_os" {
  description = "OS image key for node pool (provider-specific)."
  type        = string
}

variable "node_pool_key_pair" {
  description = "Huawei key pair name for CCE worker nodes. Required unless node_pool_password is provided."
  type        = string
  default     = null
}

variable "node_pool_password" {
  description = "Optional node password for CCE workers (alternative to node_pool_key_pair)."
  type        = string
  sensitive   = true
  default     = null
}

variable "node_pool_initial_node_count" {
  description = "Initial node count per cluster node pool (MVP)."
  type        = number
  default     = 1
}

variable "node_pool_data_volume_type" {
  description = "Data volume type for worker nodes (needed for some flavors)."
  type        = string
  default     = "SSD"
}

variable "node_pool_data_volume_size" {
  description = "Data volume size in GB for worker nodes."
  type        = number
  default     = 100
}
