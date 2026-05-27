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

variable "network_domains" {
  description = "Network domains keyed by logical name."
  type = map(object({
    cidr_block        = string
    subnet_cidr       = string
    gateway_ip        = string
    availability_zone = string
  }))
}

variable "huaweicloud_access_key" {
  description = "Huawei Cloud AK for Terraform runner (tfvars o TF_VAR_huaweicloud_access_key)."
  type        = string
  sensitive   = true
}

variable "huaweicloud_secret_key" {
  description = "Huawei Cloud SK for Terraform runner (tfvars o TF_VAR_huaweicloud_secret_key)."
  type        = string
  sensitive   = true
}

variable "vpc_peerings" {
  description = "Optional same-region VPC peering pairs between network domains. Creates peering + bidirectional routes."
  type = list(object({
    requester_domain = string
    accepter_domain  = string
    enabled          = optional(bool, true)
  }))
  default = []

  validation {
    condition = alltrue([
      for p in var.vpc_peerings :
      p.requester_domain != p.accepter_domain
    ])
    error_message = "Each peering pair must use two distinct domains."
  }
}
