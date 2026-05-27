resource "huaweicloud_vpc" "domain" {
  for_each = var.network_domains

  name = local.vpc_names[each.key]
  cidr = each.value.cidr_block
}

resource "huaweicloud_vpc_subnet" "domain" {
  for_each = var.network_domains

  name              = local.subnet_names[each.key]
  cidr              = each.value.subnet_cidr
  gateway_ip        = each.value.gateway_ip
  vpc_id            = huaweicloud_vpc.domain[each.key].id
  availability_zone = each.value.availability_zone
}
