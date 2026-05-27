locals {
  subnet_entries = merge(flatten([
    for domain, spec in var.cce_subnets_by_domain : [
      for sn_name, sn in spec.subnets : {
        "${domain}__${sn_name}" = {
          domain            = domain
          sn_name           = sn_name
          cidr              = sn.cidr
          gateway_ip        = sn.gateway_ip
          vpc_id            = spec.vpc_id
          availability_zone = coalesce(try(sn.availability_zone, null), var.default_availability_zone)
        }
      }
    ]
  ])...)
}

resource "huaweicloud_vpc_subnet" "cce" {
  for_each = local.subnet_entries

  name              = "${var.org}-${var.region}-${each.value.domain}-${each.value.sn_name}"
  cidr              = each.value.cidr
  gateway_ip        = each.value.gateway_ip
  vpc_id            = each.value.vpc_id
  availability_zone = each.value.availability_zone

  tags = merge(var.tags, {
    role = "cce-nodes"
  })
}
