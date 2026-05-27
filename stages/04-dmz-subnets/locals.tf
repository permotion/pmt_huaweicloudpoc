locals {
  global_tags = {
    owner       = var.owner
    cost_center = var.cost_center
    stage       = "04-dmz-subnets"
  }

  network_vpc_ids = data.terraform_remote_state.network.outputs.network_vpc_ids

  extra_subnets_by_domain = {
    for domain, subnets in var.dmz_segments : domain => {
      vpc_id  = local.network_vpc_ids[domain]
      subnets = subnets
    }
  }

  # NAT: dominios donde se despliega (null = todos los definidos en dmz_segments).
  nat_domains_effective = var.enable_nat_gateway ? (
    var.nat_gateway_domains != null ? var.nat_gateway_domains : keys(var.dmz_segments)
  ) : []

  # Una regla SNAT por cada subred extra del stage en cada dominio NAT (comparten la misma EIP del NAT).
  nat_snat_pairs = flatten([
    for domain in local.nat_domains_effective : [
      for seg in keys(var.dmz_segments[domain]) : {
        key     = "${domain}__${seg}"
        domain  = domain
        segment = seg
      }
    ]
  ])
}
