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
  description = "Object key for 03-network remote state (must expose network_vpc_ids / network_subnet_ids for apig_network_domain)."
  type        = string
}

variable "ingress_platform_state_key" {
  description = "Object key for 08-ingress-platform remote state."
  type        = string
}

variable "apig_network_domain" {
  description = "Logical domain key used in 03-network outputs (VPC + principal subnet for placing the APIG instance)."
  type        = string
}

variable "ingress_domain" {
  description = "Domain key used in 08 outputs (ingress_private_elb_vips_by_domain)."
  type        = string
}

variable "apig_subnet_id" {
  description = "Optional subnet ID for the dedicated APIG instance. If null, uses network_subnet_ids[apig_network_domain] from 03-network."
  type        = string
  default     = null
}

variable "apig_edition" {
  description = "Dedicated APIG edition (cost vs capacity). Examples: BASIC, PROFESSIONAL."
  type        = string
  default     = "BASIC"
}

variable "apig_bandwidth_size" {
  description = "Egress bandwidth for the dedicated APIG instance (see Huawei docs for valid range)."
  type        = number
  default     = 5
}

variable "apig_ingress_bandwidth_size" {
  description = "Ingress (public inbound) bandwidth for dedicated APIG. Set with apig_ingress_bandwidth_charging_mode to enable public inbound EIP from Terraform."
  type        = number
  default     = null
}

variable "apig_ingress_bandwidth_charging_mode" {
  description = "Charging mode for ingress public bandwidth. Required with apig_ingress_bandwidth_size (for example: bandwidth)."
  type        = string
  default     = null
}

variable "apig_environment_name" {
  description = "Suffix for the APIG environment name. Terraform builds the cloud name as \"{org}_{network_domain}_{suffix}\" (hyphens → underscores, max 64 chars) to avoid collision with Huawei default env \"release\" (APIG.3205)."
  type        = string
  default     = "release"
}

variable "backend_demo_path" {
  description = "Public path prefix on APIG for the demo API (maps to ingress demo app)."
  type        = string
  default     = "/demo"
}

variable "backend_http_port" {
  description = "Port on the private ELB / ingress listener (HTTP)."
  type        = number
  default     = 80
}

variable "backend_host_header" {
  description = "Host header sent to the private ELB (must match Ingress rules on Kubernetes, e.g. whoami demo)."
  type        = string
}

variable "enable_ms_core_api" {
  description = "Create and publish an APIG API for ms-core (stage 13) in the DEFAULT group, same pattern as whoami demo."
  type        = bool
  default     = true
}

variable "ms_core_public_path" {
  description = "Public path on APIG EIP (Prefix match). Example: /v3/ms-core matches /v3/ms-core/actuator/health."
  type        = string
  default     = "/v3/ms-core"
}

variable "ms_core_backend_web_path" {
  description = "Path forwarded to the private ELB/Ingress (usually same prefix as the Spring app)."
  type        = string
  default     = "/v3/ms-core"
}

variable "ms_core_backend_host_header" {
  description = "Host header for the ms-core Ingress. Must match the ingress host configured for your app."
  type        = string
  default     = "ms-core.dev.internal"
}

variable "enterprise_project_id" {
  description = <<-EOT
    Explicit Enterprise Project UUID. Leave empty to use enterprise_project_name or the default EPS resolved via API (see README).
    Special value "0" asks Huawei for the platform default enterprise project (same as EPS API).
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
  description = <<-EOT
    Enterprise project name as shown in the Huawei console. Used only when enterprise_project_id is empty.
    Resolved with data.huaweicloud_enterprise_project (calls EPS List API). Fuzzy rules apply on Huawei side.
  EOT
  type        = string
  default     = null
}
