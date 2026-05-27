variable "org" {
  description = "Organization short name."
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. dev, prod)."
  type        = string
}

variable "region" {
  description = "Huawei Cloud region code."
  type        = string
}

variable "tenant_namespaces" {
  description = "Tenant to namespaces mapping for scoping developer access."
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
  description = "Full name by IAM username to populate user descriptions."
  type        = map(string)
  default     = {}
}

variable "create_users" {
  description = "If true, create IAM users from group_members and manage memberships automatically."
  type        = bool
  default     = false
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

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
