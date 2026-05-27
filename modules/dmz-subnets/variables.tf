variable "org" {
  description = "Organization short name (subnet name prefix)."
  type        = string
}

variable "region" {
  description = "Huawei Cloud region code (subnet name prefix)."
  type        = string
}

variable "availability_zone" {
  description = "AZ for all extra subnets (alinear con stage 03-network, ej. eu-west-101a)."
  type        = string
}

variable "extra_subnets_by_domain" {
  description = <<-EOT
    Extra subnets attached to an existing VPC per network domain (same keys as stage 03-network).
    Each subnet needs a unique CIDR inside the VPC CIDR and a gateway_ip (typically .1 of that subnet).
  EOT
  type = map(object({
    vpc_id = string
    subnets = map(object({
      cidr       = string
      gateway_ip = string
    }))
  }))
}

variable "tags" {
  description = "Common tags applied to subnets."
  type        = map(string)
  default     = {}
}
