variable "org" {
  description = "Organization short name."
  type        = string
  default     = "acme"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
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

variable "tenant_namespaces" {
  description = "Tenant to namespaces mapping."
  type        = map(list(string))
  default     = {}
}

variable "group_members" {
  description = "IAM usernames by profile (admin, developer, readonly)."
  type        = map(list(string))
  default     = {}
}

variable "group_member_ids" {
  description = "IAM user IDs by profile (admin, developer, readonly)."
  type        = map(list(string))
  default     = {}
}

variable "user_full_names" {
  description = "Full name by IAM username."
  type        = map(string)
  default     = {}
}

variable "create_users" {
  description = "If true, create IAM users from group_members."
  type        = bool
  default     = true
}

variable "domain_id" {
  description = "Huawei Cloud account/domain ID."
  type        = string
  default     = ""
}

variable "project_ids" {
  description = "Project IDs by logical key (e.g. eu_prod, eu_dev, us_prod)."
  type        = map(string)
  default     = {}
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
