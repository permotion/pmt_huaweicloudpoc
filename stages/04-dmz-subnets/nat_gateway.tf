# NAT Gateway publico + SNAT + ruta por defecto: salida a Internet compartida (EIP) para subredes extra
# y para la subred principal del stage 03 (misma VPC / misma tabla de rutas por defecto).

resource "huaweicloud_vpc_eip" "nat" {
  for_each = toset(local.nat_domains_effective)

  publicip {
    type = var.nat_gateway_eip_publicip_type
  }

  bandwidth {
    name        = "${var.org}-${var.region}-${each.key}-nat-eip-bw"
    size        = var.nat_gateway_eip_bandwidth_mbps
    share_type  = "PER"
    charge_mode = "traffic"
  }

  tags = merge(local.global_tags, {
    network_domain = each.key
    role           = "nat-gateway-eip"
  })
}

resource "huaweicloud_nat_gateway" "this" {
  for_each = toset(local.nat_domains_effective)

  name      = "${var.org}-${var.region}-${each.key}-nat"
  vpc_id    = local.network_vpc_ids[each.key]
  subnet_id = module.dmz_subnets.subnet_ids_by_domain[each.key][var.nat_gateway_subnet_segment]
  spec      = var.nat_gateway_spec

  tags = merge(local.global_tags, {
    network_domain = each.key
    role           = "nat-gateway"
  })

  lifecycle {
    precondition {
      condition     = contains(keys(var.dmz_segments[each.key]), var.nat_gateway_subnet_segment)
      error_message = "nat_gateway_subnet_segment debe existir en dmz_segments para el dominio ${each.key}."
    }
  }

  depends_on = [module.dmz_subnets]
}

resource "huaweicloud_nat_snat_rule" "subnet" {
  for_each = { for p in local.nat_snat_pairs : p.key => p }

  nat_gateway_id = huaweicloud_nat_gateway.this[each.value.domain].id
  floating_ip_id = huaweicloud_vpc_eip.nat[each.value.domain].id
  subnet_id      = module.dmz_subnets.subnet_ids_by_domain[each.value.domain][each.value.segment]

  depends_on = [
    module.dmz_subnets,
    huaweicloud_nat_gateway.this,
    huaweicloud_vpc_eip.nat,
  ]
}

resource "huaweicloud_vpc_route" "internet_via_nat" {
  for_each = toset(local.nat_domains_effective)

  vpc_id      = local.network_vpc_ids[each.key]
  destination = "0.0.0.0/0"
  type        = "nat"
  nexthop     = huaweicloud_nat_gateway.this[each.key].id
  description = "Internet via NAT (${each.key}, stage 04)"

  depends_on = [
    huaweicloud_nat_gateway.this,
    huaweicloud_nat_snat_rule.subnet,
  ]
}
