locals {
  global_tags = {
    owner       = var.owner
    cost_center = var.cost_center
    stage       = "06-cce-subnets"
  }

  network_vpc_ids = data.terraform_remote_state.network.outputs.network_vpc_ids

  cce_subnets_by_domain = {
    for domain, subnets in var.cce_segments : domain => {
      vpc_id  = local.network_vpc_ids[domain]
      subnets = subnets
    }
  }

  nat_domains_effective = var.enable_cce_nat_gateway ? (
    var.cce_nat_gateway_domains != null ? var.cce_nat_gateway_domains : keys(var.cce_segments)
  ) : []

  nat_snat_pairs = flatten([
    for domain in local.nat_domains_effective : [
      for seg in keys(var.cce_segments[domain]) : {
        key     = "${domain}__${seg}"
        domain  = domain
        segment = seg
      }
    ]
  ])

  cce_nodepool_subnet_ids_by_domain = {
    for domain, subnet_map in module.cce_subnets.subnet_ids_by_domain :
    domain => [for k in sort(keys(subnet_map)) : subnet_map[k]]
  }
}
