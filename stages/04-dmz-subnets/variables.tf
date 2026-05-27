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
  description = "Object key for the Network stage remote state."
  type        = string
}

variable "availability_zone" {
  description = "AZ para todas las subredes extra DMZ (misma que la subred principal del 03 si aplica)."
  type        = string
  default     = "eu-west-101a"
}

variable "dmz_segments" {
  description = <<-EOT
    Por dominio (misma clave que en stage 03-network), subredes extra a crear.
    Omitir un dominio (ej. eu-dev) si no necesita DMZ/public-edge: no se crean subredes extra en esa VPC.
    CIDRs disjuntos entre si y respecto de la subred principal del 03-network.
  EOT
  type = map(map(object({
    cidr       = string
    gateway_ip = string
  })))
}

variable "enable_nat_gateway" {
  type        = bool
  default     = false
  description = "Si true, despliega NAT Gateway publico + EIP + SNAT por subred extra y ruta 0.0.0.0/0 hacia el NAT en la VPC (tabla por defecto). Activar con cuidado: cambia la salida a Internet de toda la VPC."
}

variable "nat_gateway_domains" {
  type        = list(string)
  default     = null
  description = "Subconjunto de claves de dmz_segments donde crear NAT. null = todas las claves de dmz_segments (solo si enable_nat_gateway)."
}

variable "nat_gateway_subnet_segment" {
  type        = string
  default     = "public-edge"
  description = "Segmento (debe existir en dmz_segments) donde se crea el NAT; suele ser public-edge."
}

variable "nat_gateway_spec" {
  type        = string
  default     = "1"
  description = "Especificacion Huawei del NAT (1-4, capacidad SNAT creciente)."
}

variable "nat_gateway_eip_bandwidth_mbps" {
  type        = number
  default     = 5
  description = "Ancho de banda de la EIP asociada al SNAT (Mbps)."
}

variable "nat_gateway_eip_publicip_type" {
  type        = string
  default     = "5_bgp"
  description = "Tipo de IP publica de la EIP del NAT."
}
