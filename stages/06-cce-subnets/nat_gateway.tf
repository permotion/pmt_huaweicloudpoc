resource "huaweicloud_vpc_eip" "cce_nat" {
  for_each = toset(local.nat_domains_effective)

  publicip {
    type = var.cce_nat_gateway_eip_publicip_type
  }

  bandwidth {
    name        = "${var.org}-${var.region}-${each.key}-cce-nat-eip-bw"
    size        = var.cce_nat_gateway_eip_bandwidth_mbps
    share_type  = "PER"
    charge_mode = "traffic"
  }

  tags = merge(local.global_tags, {
    network_domain = each.key
    role           = "cce-nat-gateway-eip"
  })
}

resource "huaweicloud_nat_gateway" "cce" {
  for_each = toset(local.nat_domains_effective)

  name      = "${var.org}-${var.region}-${each.key}-cce-nat"
  vpc_id    = local.network_vpc_ids[each.key]
  subnet_id = module.cce_subnets.subnet_ids_by_domain[each.key][var.cce_nat_gateway_subnet_segment]
  spec      = var.cce_nat_gateway_spec

  tags = merge(local.global_tags, {
    network_domain = each.key
    role           = "cce-nat-gateway"
  })

  depends_on = [module.cce_subnets]
}

resource "huaweicloud_nat_snat_rule" "cce_subnet" {
  for_each = { for p in local.nat_snat_pairs : p.key => p }

  nat_gateway_id = huaweicloud_nat_gateway.cce[each.value.domain].id
  floating_ip_id = huaweicloud_vpc_eip.cce_nat[each.value.domain].id
  subnet_id      = module.cce_subnets.subnet_ids_by_domain[each.value.domain][each.value.segment]

  depends_on = [
    module.cce_subnets,
    huaweicloud_nat_gateway.cce,
    huaweicloud_vpc_eip.cce_nat,
  ]
}

resource "huaweicloud_vpc_route" "internet_via_cce_nat" {
  for_each = var.cce_manage_default_route ? toset(local.nat_domains_effective) : toset([])

  vpc_id      = local.network_vpc_ids[each.key]
  destination = "0.0.0.0/0"
  type        = "nat"
  nexthop     = huaweicloud_nat_gateway.cce[each.key].id
  description = "Internet via CCE NAT (${each.key}, stage 06)"

  depends_on = [
    huaweicloud_nat_gateway.cce,
    huaweicloud_nat_snat_rule.cce_subnet,
  ]
}
