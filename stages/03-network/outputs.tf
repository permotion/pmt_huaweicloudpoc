output "network_vpc_ids" {
  description = "VPC IDs by network domain."
  value       = module.network.vpc_ids
}

output "network_subnet_ids" {
  description = "Subnet IDs by network domain."
  value       = module.network.subnet_ids
}

output "network_subnet_availability_zones" {
  description = "AZ of each primary subnet (same keys as network_subnet_ids)."
  value       = module.network.subnet_availability_zones
}

output "network_vpc_cidrs" {
  description = "VPC CIDR blocks by network domain."
  value       = module.network.vpc_cidrs
}

output "network_subnet_cidrs" {
  description = "Primary subnet CIDRs by network domain."
  value       = module.network.subnet_cidrs
}

output "network_subnet_gateway_ips" {
  description = "Primary subnet gateway IPs by network domain."
  value       = module.network.subnet_gateway_ips
}

output "network_vpc_peering_ids" {
  description = "VPC peering connection IDs keyed by requester->accepter domain pair."
  value       = { for k, v in huaweicloud_vpc_peering_connection.domain_pair : k => v.id }
}
