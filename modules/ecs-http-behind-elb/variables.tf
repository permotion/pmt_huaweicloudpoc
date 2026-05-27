variable "name_prefix" {
  type = string
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR de la VPC (ingress TCP/80 desde la red interna + health ELB)."
}

variable "subnet_lb_id" {
  type        = string
  description = "Subred donde se crea el VIP del balanceador (p. ej. public-edge)."
}

variable "subnet_ecs_id" {
  type        = string
  description = "Subred de la ECS backend (p. ej. dmz)."
}

variable "key_pair" {
  type        = string
  description = "Key pair al crear la ECS; para rotar en VM existente usa -replace en huaweicloud_compute_instance.backend."
}

variable "image_name" {
  type = string
}

variable "image_visibility" {
  type    = string
  default = "public"
}

variable "flavor_id" {
  type    = string
  default = ""
}

variable "flavor_min_cpu" {
  type    = number
  default = 1
}

variable "flavor_min_memory_gb" {
  type    = number
  default = 1
}

variable "elb_health_source_cidr" {
  type        = string
  default     = "100.125.0.0/16"
  description = "Segmento de health checks / trafico del ELB compartido en Huawei Cloud."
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
  type    = string
  default = ""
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
