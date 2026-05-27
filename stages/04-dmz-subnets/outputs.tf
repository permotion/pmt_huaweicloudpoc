output "dmz_subnet_ids_by_domain" {
  description = "Extra subnet IDs (dmz, public-edge, private-obs, etc.) keyed by network domain."
  value       = module.dmz_subnets.subnet_ids_by_domain
}

output "dmz_subnet_cidrs_by_domain" {
  description = "CIDR map mirroring dmz_subnet_ids_by_domain."
  value       = module.dmz_subnets.subnet_cidrs_by_domain
}

output "dmz_availability_zone" {
  description = "AZ aplicada a todas las subredes extra de este stage."
  value       = var.availability_zone
}

output "dmz_subnet_availability_zones_by_domain" {
  description = "Misma forma que dmz_subnet_ids_by_domain; valor AZ por subred (post-apply)."
  value       = module.dmz_subnets.subnet_availability_zones_by_domain
}

output "nat_gateway_ids_by_domain" {
  description = "IDs de NAT Gateway por dominio (mapa vacio si enable_nat_gateway es false)."
  value       = { for k, v in huaweicloud_nat_gateway.this : k => v.id }
}

output "nat_gateway_eip_addresses_by_domain" {
  description = "Direcciones EIP de salida SNAT por dominio."
  value       = { for k, v in huaweicloud_vpc_eip.nat : k => v.address }
}
