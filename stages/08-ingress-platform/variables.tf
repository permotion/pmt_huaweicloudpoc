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
  description = "Object key for 03-network remote state."
  type        = string
}

variable "cce_subnets_state_key" {
  description = "Object key for 06-cce-subnets remote state."
  type        = string
}

variable "ingress_domains" {
  description = "Domains where a private ELB should be created for ingress."
  type        = list(string)
  default     = ["eu-dev"]
}

variable "default_ingress_elb_subnet_segment" {
  description = "Default CCE subnet segment used to place the private ELB VIP (must exist in 06 outputs for each domain)."
  type        = string
  default     = "cce-101a"
}

variable "ingress_elb_subnet_segment_by_domain" {
  description = "Optional override of ELB subnet segment per domain."
  type        = map(string)
  default     = {}
}
