output "enterprise_project_id_resolved" {
  description = "Enterprise Project ID applied to RDS."
  value       = local.resolved_enterprise_project_id
}

output "rds_instance_id" {
  description = "RDS instance ID."
  value       = huaweicloud_rds_instance.poc.id
}

output "rds_private_ip" {
  description = "Primary private IP of the RDS instance."
  value       = try(huaweicloud_rds_instance.poc.private_ips[0], null)
}

output "rds_port" {
  description = "MySQL port."
  value       = var.rds_port
}

output "rds_subnet_id_used" {
  description = "Subnet ID where RDS was placed."
  value       = local.subnet_id
}

output "rds_network_domain" {
  description = "Network domain key used for VPC/subnet resolution."
  value       = var.rds_network_domain
}

output "rds_client_cidr_effective" {
  description = "Primary CIDR used for MySQL SG ingress (VPC of rds_network_domain or rds_client_cidr override)."
  value       = local.rds_client_cidr_effective
}

output "rds_mysql_ingress_cidrs" {
  description = "All IPv4 CIDRs allowed on SG for MySQL (primary + extras + peer VPC CIDRs from rds_mysql_client_peer_domains)."
  value       = local.rds_mysql_ingress_cidrs
}

output "rds_mysql_peer_vpc_cidrs" {
  description = "VPC CIDRs pulled from 03-network for rds_mysql_client_peer_domains (informational)."
  value       = local.rds_mysql_peer_vpc_cidrs
}

output "rds_flavor_effective" {
  description = "Flavor applied to the RDS instance."
  value       = local.rds_flavor_effective
}

output "rds_time_zone" {
  description = "Time zone configured on the RDS instance (see Huawei API / console)."
  value       = huaweicloud_rds_instance.poc.time_zone
}

output "rds_admin_password_generated" {
  description = "Only set when rds_admin_password was left empty: random password used at create time. Rotate after first login."
  value       = var.rds_admin_password == "" ? random_password.rds_admin[0].result : null
  sensitive   = true
}
