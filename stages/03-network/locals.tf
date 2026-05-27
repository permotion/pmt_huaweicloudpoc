locals {
  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = "shared"
    region      = var.region
    domain      = "network"
    owner       = var.owner
    cost_center = var.cost_center
  }

  peering_pairs = {
    for p in var.vpc_peerings :
    "${p.requester_domain}->${p.accepter_domain}" => p
    if try(p.enabled, true)
  }

  peering_routes = merge(
    {
      for k, p in local.peering_pairs :
      "${k}:requester_to_accepter" => {
        peering_key      = k
        route_vpc_domain = p.requester_domain
        destination_cidr = var.network_domains[p.accepter_domain].cidr_block
      }
    },
    {
      for k, p in local.peering_pairs :
      "${k}:accepter_to_requester" => {
        peering_key      = k
        route_vpc_domain = p.accepter_domain
        destination_cidr = var.network_domains[p.requester_domain].cidr_block
      }
    }
  )
}
