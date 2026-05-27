variable "org" {
  type    = string
  default = "acme"
}

variable "region" {
  type = string
}

variable "owner" {
  type = string
}

variable "cost_center" {
  type = string
}

variable "huaweicloud_access_key" {
  type      = string
  sensitive = true
}

variable "huaweicloud_secret_key" {
  type      = string
  sensitive = true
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
  type = string
}

variable "network_domain" {
  type        = string
  description = "Dominio con subredes en el state 04 (p. ej. eu-prod)."
}

variable "dmz_state_key" {
  type        = string
  description = "OBS key del stage 04-dmz-subnets."
}

variable "enable_dmz_multiport" {
  type        = bool
  default     = true
  description = "Crear ECS en DMZ (22/80/UDP 51820). Ver dmz_multiport.tf."
}

variable "enable_elb_web" {
  type        = bool
  default     = true
  description = "Crear ELB + ECS demo HTTP. Ver elb_web.tf."
}

variable "dmz_host_subnet_segment" {
  type        = string
  default     = "dmz"
  description = "Subred logica para la ECS dmz_multiport (outputs del 04)."
}

variable "dmz_allow_access_cidr" {
  type        = string
  default     = "0.0.0.0/0"
  description = "CIDR para TCP 22, TCP 80 y UDP 51820 en la ECS DMZ."
}

variable "dmz_open_wireguard_tcp_51820" {
  type    = bool
  default = false
}

variable "dmz_associate_public_eip" {
  type    = bool
  default = true
}

variable "dmz_eip_bandwidth_mbps" {
  type    = number
  default = 5
}

variable "dmz_eip_publicip_type" {
  type    = string
  default = "5_bgp"
}

variable "elb_subnet_segment" {
  type        = string
  default     = "public-edge"
  description = "Subred del VIP del ELB."
}

variable "elb_ecs_backend_subnet_segment" {
  type        = string
  default     = "public-edge"
  description = "Subred de la ECS detras del ELB."
}

variable "elb_eip_bandwidth_mbps" {
  type    = number
  default = 5
}

variable "elb_eip_publicip_type" {
  type    = string
  default = "5_bgp"
}

variable "ecs_key_pair" {
  type        = string
  description = "Key pair para nuevas ECS. Si las instancias ya existen con otro nombre, Terraform no actualiza key_pair in-place (ignore_changes); rota con: terraform apply -var-file=terraform.tfvars -replace='module.dmz_host[0].huaweicloud_compute_instance.this' -replace='module.web_demo[0].huaweicloud_compute_instance.backend'"
}

variable "ecs_image_name" {
  type = string
}

variable "ecs_flavor_id" {
  type    = string
  default = ""
}

check "at_least_one_workload" {
  assert {
    condition     = var.enable_dmz_multiport || var.enable_elb_web
    error_message = "Activa enable_dmz_multiport o enable_elb_web (o ambas)."
  }
}
