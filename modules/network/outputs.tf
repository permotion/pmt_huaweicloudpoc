output "vpc_ids" {
  description = "VPC IDs by domain."
  value       = { for k, v in huaweicloud_vpc.domain : k => v.id }
}

output "subnet_ids" {
  description = "Subnet IDs by domain."
  value       = { for k, v in huaweicloud_vpc_subnet.domain : k => v.id }
}

output "subnet_availability_zones" {
  description = "Availability zone of each primary subnet (assigned by the platform if not set explicitly)."
  value       = { for k, v in huaweicloud_vpc_subnet.domain : k => v.availability_zone }
}

output "vpc_cidrs" {
  description = "VPC CIDR by domain."
  value       = { for k, v in huaweicloud_vpc.domain : k => v.cidr }
}

output "subnet_cidrs" {
  description = "Primary subnet CIDR by domain."
  value       = { for k, v in huaweicloud_vpc_subnet.domain : k => v.cidr }
}

output "subnet_gateway_ips" {
  description = "Primary subnet gateway IP by domain."
  value       = { for k, v in huaweicloud_vpc_subnet.domain : k => v.gateway_ip }
}

output "network_domains" {
  description = "Network domain config consumed by the module."
  value       = var.network_domains
}
