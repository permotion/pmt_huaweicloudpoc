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
  description = "Object key for 03-network remote state (must expose network_vpc_ids / network_subnet_ids / network_subnet_availability_zones / network_vpc_cidrs for rds_network_domain)."
  type        = string
}

variable "rds_network_domain" {
  description = "Logical domain key in 03-network outputs where the RDS subnet lives (e.g. eu-dev). Default subnet: principal subnet from 03 (network_subnet_ids[domain])."
  type        = string
}

variable "rds_subnet_id" {
  description = "Optional explicit subnet ID for RDS. If empty, uses network_subnet_ids[rds_network_domain] from 03-network."
  type        = string
  default     = null
}

variable "rds_client_cidr" {
  description = "Primary CIDR for MySQL SG ingress. If empty, defaults to the VPC CIDR of rds_network_domain. Use rds_mysql_extra_client_cidrs for other VPCs (e.g. DMZ bastion)."
  type        = string
  default     = ""
}

variable "rds_mysql_extra_client_cidrs" {
  description = "Additional IPv4 CIDRs allowed to reach MySQL on RDS (one SG rule each). Use for bastion/DMZ VPC peered to rds_network_domain (e.g. 10.30.0.0/16 when bastion is 10.30.2.x)."
  type        = list(string)
  default     = []
}

variable "rds_mysql_client_peer_domains" {
  description = "Optional network domain keys from 03-network whose VPC CIDRs are added to MySQL SG ingress (same remote state as network_state_key). Example: [\"eu-prod\"] so a bastion in eu-prod can reach RDS in eu-dev after VPC peering."
  type        = list(string)
  default     = []
}

variable "rds_flavor" {
  description = "RDS flavor name (e.g. from console). If empty, Terraform picks the first flavor from data.huaweicloud_rds_flavors matching instance_mode, vcpus, memory, and subnet AZ."
  type        = string
  default     = ""
}

variable "rds_instance_mode" {
  description = "RDS deployment mode for flavor lookup and API alignment (e.g. single, ha, replica)."
  type        = string
  default     = "single"
}

variable "rds_flavor_vcpus" {
  description = "When rds_flavor is empty, filter huaweicloud_rds_flavors by this vCPU count (e.g. 2)."
  type        = number
  default     = 2
}

variable "rds_flavor_memory" {
  description = "When rds_flavor is empty, filter huaweicloud_rds_flavors by memory in GB (e.g. 4)."
  type        = number
  default     = 4
}

variable "rds_time_zone" {
  description = <<-EOT
    Instance time zone at create time (ForceNew). Huawei RDS MySQL API accepts UTC offsets on the hour only, e.g. UTC+02:00 for Chisinau (standard), not IANA names like Europe/Chisinau.
    Range per API: UTC-12:00 through UTC+12:00 (hourly steps only).
  EOT
  type        = string
  default     = "UTC+02:00"
}

variable "rds_mysql_version" {
  description = "MySQL engine version for RDS (Huawei-supported string, e.g. 8.0)."
  type        = string
  default     = "8.0"
}

variable "rds_port" {
  description = "MySQL listen port on the RDS instance."
  type        = number
  default     = 3306
}

variable "rds_volume_type" {
  description = "RDS volume type (e.g. CLOUDSSD)."
  type        = string
  default     = "CLOUDSSD"
}

variable "rds_volume_size_gb" {
  description = "RDS data volume size in GB."
  type        = number
  default     = 40
}

variable "rds_backup_start_time" {
  description = "Daily backup window start (UTC), format HH:MM-HH:MM per Huawei API."
  type        = string
  default     = "03:00-04:00"
}

variable "rds_backup_keep_days" {
  description = "Number of days to retain automated backups."
  type        = number
  default     = 3
}

variable "rds_admin_password" {
  description = "MySQL administrator password. If empty, a random password is generated (see sensitive output)."
  type        = string
  sensitive   = true
  default     = ""
}

variable "enterprise_project_id" {
  description = <<-EOT
    Explicit Enterprise Project UUID for RDS. Leave empty to use enterprise_project_name or default EPS (id "0").
    Special value "0" uses the default enterprise project resolved via API.
  EOT
  type        = string
  default     = ""

  validation {
    condition = (
      var.enterprise_project_id == "" ||
      var.enterprise_project_id == "0" ||
      can(regex("^[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}$", var.enterprise_project_id))
    )
    error_message = "enterprise_project_id must be empty, \"0\", or a UUID."
  }
}

variable "enterprise_project_name" {
  description = "Enterprise project name as shown in the Huawei console. Used only when enterprise_project_id is empty."
  type        = string
  default     = null
}
