variable "org" {
  description = "Organization short name."
  type        = string
}

variable "region" {
  description = "Huawei Cloud region code."
  type        = string
}

variable "cluster_domains" {
  description = "CCE clusters keyed by logical domain name. Worker subnets should come from stage 06 (cce-subnets); cluster_subnet_id is the VPC subnet used by the CCE cluster resource."
  type = map(object({
    vpc_id            = string
    cluster_subnet_id = string
    node_pools = map(object({
      subnet_id         = string
      availability_zone = optional(string)
      flavor_id         = string
      node_count        = number
      name_suffix       = optional(string)
    }))
  }))
}

variable "cluster_flavor_id" {
  description = "CCE control plane flavor id (shared across clusters unless overridden later)."
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version for CCE clusters (shared across clusters unless overridden later)."
  type        = string
}

variable "container_network_type" {
  description = "CCE container network type."
  type        = string
  default     = "overlay_l2"
}

variable "authentication_mode" {
  description = "CCE authentication mode."
  type        = string
  default     = "rbac"
}

variable "node_pool_os" {
  description = "OS image key for node pool (provider-specific)."
  type        = string
  default     = "EulerOS 2.9"
}

variable "node_pool_key_pair" {
  description = "Key pair name injected into worker nodes. Required by Huawei when node_pool_password is not set."
  type        = string
  default     = null
}

variable "node_pool_password" {
  description = "Password for worker nodes (alternative to node_pool_key_pair)."
  type        = string
  sensitive   = true
  default     = null
}

variable "node_pool_runtime" {
  description = "Container runtime for node pool."
  type        = string
  default     = "containerd"
}

variable "node_pool_root_volume_type" {
  description = "Root volume type for nodes."
  type        = string
  default     = "SSD"
}

variable "node_pool_root_volume_size" {
  description = "Root volume size in GB."
  type        = number
  default     = 40
}

variable "node_pool_data_volume_type" {
  description = "Data volume type for nodes. Required by some flavors."
  type        = string
  default     = "SSD"
}

variable "node_pool_data_volume_size" {
  description = "Data volume size in GB for node pool worker disks."
  type        = number
  default     = 100
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
