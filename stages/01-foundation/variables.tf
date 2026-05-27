variable "org" {
  description = "Organization short name."
  type        = string
  default     = "acme"
}

variable "environment" {
  description = "Deployment environment (e.g. dev, prod)."
  type        = string
}

variable "region" {
  description = "Huawei Cloud region code (e.g. eu-west-101, sa-brazil-1)."
  type        = string
}

variable "domain" {
  description = "Domain tag for this stage."
  type        = string
  default     = "foundation"
}

variable "owner" {
  description = "Responsible team or owner."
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
