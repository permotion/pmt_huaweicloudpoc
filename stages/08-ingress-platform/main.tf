check "domains_exist_in_cce_subnets_state" {
  assert {
    condition = alltrue([
      for d in local.domains_effective :
      contains(keys(local.cce_subnet_ids_by_domain), d)
    ])
    error_message = "All ingress_domains must exist in 06-cce-subnets output cce_subnet_ids_by_domain."
  }
}

check "elb_segment_exists_per_domain" {
  assert {
    condition = alltrue([
      for d in local.domains_effective :
      contains(keys(local.cce_subnet_ids_by_domain[d]), local.ingress_elb_segment_by_domain[d])
    ])
    error_message = "Each ingress domain must have the selected ELB subnet segment in 06 outputs."
  }
}

resource "huaweicloud_lb_loadbalancer" "private_ingress" {
  for_each = local.domains_effective

  name = "${var.org}-${var.region}-${each.value}-ingress-elb-private"
  vip_subnet_id = coalesce(
    try(data.huaweicloud_vpc_subnet.ingress_elb_subnet[each.value].ipv4_subnet_id, null),
    data.huaweicloud_vpc_subnet.ingress_elb_subnet[each.value].id
  )
  tags = merge(local.global_tags, {
    network_domain = each.value
    role           = "ingress-private-elb"
  })
}
