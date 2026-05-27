variable "org" {
  description = "Organization short name (subnet name prefix)."
  type        = string
}

variable "region" {
  description = "Huawei Cloud region code (subnet name prefix)."
  type        = string
}

variable "default_availability_zone" {
  description = "Default AZ when a subnet omits availability_zone (single-AZ segments)."
  type        = string
}

variable "cce_subnets_by_domain" {
  description = <<-EOT
    CCE worker subnets per network domain (same keys as stage 03-network).
    Each subnet needs a unique CIDR inside the VPC and gateway_ip (typically .1).
    Use availability_zone per subnet for multi-AZ node pools.
  EOT
  type = map(object({
    vpc_id = string
    subnets = map(object({
      cidr              = string
      gateway_ip        = string
      availability_zone = optional(string)
    }))
  }))
}

variable "tags" {
  description = "Common tags applied to subnets (merged with role=cce-nodes)."
  type        = map(string)
  default     = {}
}
