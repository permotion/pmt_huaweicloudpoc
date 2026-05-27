variable "org" {
  type        = string
  default     = "acme"
  description = "Prefijo de nombres de subred."
}

variable "region" {
  type        = string
  description = "Region Huawei (ej. eu-west-101)."
}

variable "owner" {
  type = string
}

variable "cost_center" {
  type = string
}

variable "remote_state_bucket" {
  type = string
}

variable "remote_state_region" {
  type    = string
  default = "us-east-1"
}

variable "remote_state_endpoint" {
  type = string
}

variable "network_state_key" {
  type        = string
  description = "Clave OBS del state de stages/03-network."
}

variable "default_availability_zone" {
  type        = string
  default     = "eu-west-101a"
  description = "AZ por defecto para segmentos sin availability_zone (tipico prod mon-AZ o segmento unico)."
}

variable "cce_segments" {
  description = <<-EOT
    Subredes CCE por dominio (mismas claves que network_domains en 03).
    En este stage se despliega un solo dominio por state (dev vs prod) usando -var-file.
  EOT
  type = map(map(object({
    cidr              = string
    gateway_ip        = string
    availability_zone = optional(string)
  })))
}

variable "enable_cce_nat_gateway" {
  type        = bool
  default     = false
  description = "Si true, crea NAT Gateway + EIP + SNAT para segmentos CCE. La ruta 0.0.0.0/0 opcionalmente con cce_manage_default_route."
}

variable "cce_manage_default_route" {
  type        = bool
  default     = true
  description = <<-EOT
    Si true y enable_cce_nat_gateway, crea ruta VPC 0.0.0.0/0 -> NAT CCE (type nat).
    Si la VPC ya tiene esa ruta (VPC.2812), pon false o importa la ruta existiente.
  EOT
}

variable "cce_nat_gateway_domains" {
  type        = list(string)
  default     = null
  description = "Dominios donde crear NAT CCE. null = todos los dominios definidos en cce_segments."
}

variable "cce_nat_gateway_subnet_segment" {
  type        = string
  default     = "cce-101a"
  description = "Segmento de cce_segments donde se ancla el NAT Gateway (debe existir en cada dominio NAT)."
}

variable "cce_nat_gateway_spec" {
  type        = string
  default     = "1"
  description = "Especificacion Huawei del NAT (1-4)."
}

variable "cce_nat_gateway_eip_bandwidth_mbps" {
  type        = number
  default     = 5
  description = "Ancho de banda (Mbps) de la EIP del NAT CCE."
}

variable "cce_nat_gateway_eip_publicip_type" {
  type        = string
  default     = "5_bgp"
  description = "Tipo de IP publica para la EIP del NAT CCE."
}

variable "huaweicloud_access_key" {
  type      = string
  sensitive = true
}

variable "huaweicloud_secret_key" {
  type      = string
  sensitive = true
}
