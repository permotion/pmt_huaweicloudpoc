check "vpc_peerings_domains_exist" {
  assert {
    condition = alltrue([
      for p in var.vpc_peerings :
      contains(keys(var.network_domains), p.requester_domain) && contains(keys(var.network_domains), p.accepter_domain)
    ])
    error_message = "All vpc_peerings domains must exist in network_domains."
  }
}

resource "huaweicloud_vpc_peering_connection" "domain_pair" {
  for_each = local.peering_pairs

  name        = "${var.org}-${var.region}-${each.value.requester_domain}-to-${each.value.accepter_domain}-peer"
  vpc_id      = module.network.vpc_ids[each.value.requester_domain]
  peer_vpc_id = module.network.vpc_ids[each.value.accepter_domain]
}

resource "huaweicloud_vpc_route" "peering" {
  for_each = local.peering_routes

  vpc_id      = module.network.vpc_ids[each.value.route_vpc_domain]
  destination = each.value.destination_cidr
  type        = "peering"
  nexthop     = huaweicloud_vpc_peering_connection.domain_pair[each.value.peering_key].id
  description = "vpc-peering-route"
}
