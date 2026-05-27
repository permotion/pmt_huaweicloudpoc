output "cce_subnet_ids_by_domain" {
  description = "IDs de subredes CCE por dominio y nombre logico."
  value       = module.cce_subnets.subnet_ids_by_domain
}

output "cce_subnet_cidrs_by_domain" {
  description = "CIDR de subredes CCE por dominio."
  value       = module.cce_subnets.subnet_cidrs_by_domain
}

output "cce_subnet_availability_zones_by_domain" {
  description = "AZ por subred CCE."
  value       = module.cce_subnets.subnet_availability_zones_by_domain
}

output "cce_nodepool_subnet_ids_by_domain" {
  description = "Lista ordenada de subnet IDs CCE por dominio (estable por nombre de segmento)."
  value       = local.cce_nodepool_subnet_ids_by_domain
}

output "cce_nat_gateway_ids_by_domain" {
  description = "IDs de NAT Gateway CCE por dominio (mapa vacio si enable_cce_nat_gateway es false)."
  value       = { for k, v in huaweicloud_nat_gateway.cce : k => v.id }
}

output "cce_nat_gateway_eip_addresses_by_domain" {
  description = "EIPs del NAT CCE por dominio (mapa vacio si enable_cce_nat_gateway es false)."
  value       = { for k, v in huaweicloud_vpc_eip.cce_nat : k => v.address }
}

output "cce_egress_enabled_by_domain" {
  description = "Mapa dominio -> bool indicando si el dominio esta incluido para NAT/egress en este stage."
  value       = { for d in keys(var.cce_segments) : d => contains(local.nat_domains_effective, d) }
}
