output "subnet_ids_by_domain" {
  description = "Map domain -> logical subnet name -> subnet id."
  value = {
    for domain, spec in var.extra_subnets_by_domain : domain => {
      for sn_name, _ in spec.subnets :
      sn_name => huaweicloud_vpc_subnet.extra["${domain}__${sn_name}"].id
    }
  }
}

output "subnet_cidrs_by_domain" {
  description = "Map domain -> logical subnet name -> CIDR (for documentation and SG rules)."
  value = {
    for domain, spec in var.extra_subnets_by_domain : domain => {
      for sn_name, sn in spec.subnets :
      sn_name => sn.cidr
    }
  }
}

output "subnet_availability_zones_by_domain" {
  description = "Map domain -> logical subnet name -> AZ (misma para todas si se usa una sola variable availability_zone)."
  value = {
    for domain, spec in var.extra_subnets_by_domain : domain => {
      for sn_name, _ in spec.subnets :
      sn_name => huaweicloud_vpc_subnet.extra["${domain}__${sn_name}"].availability_zone
    }
  }
}
