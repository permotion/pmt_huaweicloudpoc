variable "name_prefix" {
  type        = string
  description = "Prefix for ECS, SG, and EIP names."
}

variable "subnet_id" {
  type        = string
  description = "Subnet UUID (DMZ) for the primary NIC."
}

variable "key_pair" {
  type        = string
  description = "Nombre del key pair en Huawei; se aplica al crear la ECS. Para rotar clave en una VM existente usa terraform apply -replace en la instancia (el hot-swap KPS suele fallar)."
}

variable "image_name" {
  type        = string
  description = "Public image display name (exact)."
}

variable "image_visibility" {
  type    = string
  default = "public"
}

variable "flavor_id" {
  type        = string
  default     = ""
  description = "Flavor id; empty picks smallest 1 vCPU / 1 GiB in subnet AZ."
}

variable "flavor_min_cpu" {
  type    = number
  default = 1
}

variable "flavor_min_memory_gb" {
  type    = number
  default = 1
}

variable "allow_access_cidr" {
  type        = string
  default     = "0.0.0.0/0"
  description = "CIDR allowed on TCP 22, TCP 80, and UDP 51820 (ajustar en prod)."
}

variable "kps_keypair_replace_cidr" {
  type        = string
  default     = "100.125.0.0/16"
  description = "CIDR de gestion Huawei (KPS) para reemplazo de key pair in-place; requiere TCP 22 abierto hacia la ECS. Ver DEW FAQ key pair replace."
}

variable "open_wireguard_tcp_51820" {
  type        = bool
  default     = false
  description = "If true, also allow TCP 51820 (WireGuard suele usar UDP 51820)."
}

variable "associate_public_eip" {
  type        = bool
  default     = true
  description = "EIP en la ECS (apt/updates); desactivar si solo salida por NAT."
}

variable "eip_bandwidth_mbps" {
  type    = number
  default = 5
}

variable "eip_publicip_type" {
  type    = string
  default = "5_bgp"
}

variable "user_data" {
  type        = string
  default     = ""
  description = "Optional cloud-config / shell."
}

variable "system_disk_type" {
  type    = string
  default = "SSD"
}

variable "system_disk_size" {
  type    = number
  default = 40
}

variable "tags" {
  type    = map(string)
  default = {}
}
