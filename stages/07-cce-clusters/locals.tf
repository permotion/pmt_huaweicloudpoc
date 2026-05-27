locals {
  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = "shared"
    region      = var.region
    domain      = "cce"
    owner       = var.owner
    cost_center = var.cost_center
  }

  network_out = data.terraform_remote_state.network.outputs
  cce_out     = data.terraform_remote_state.cce_subnets.outputs

  cce_subnet_ids_by_domain = local.cce_out.cce_subnet_ids_by_domain
  cce_az_by_domain         = local.cce_out.cce_subnet_availability_zones_by_domain

  cce_segments_per_domain = {
    for d in var.cce_cluster_domains :
    d => sort(keys(lookup(local.cce_subnet_ids_by_domain, d, {})))
  }

  cluster_domains = {
    for d in var.cce_cluster_domains : d => {
      vpc_id            = local.network_out.network_vpc_ids[d]
      cluster_subnet_id = length(local.cce_segments_per_domain[d]) > 0 ? local.cce_subnet_ids_by_domain[d][local.cce_segments_per_domain[d][0]] : local.network_out.network_subnet_ids[d]
      node_pools = length(local.cce_segments_per_domain[d]) > 0 ? {
        for segment in local.cce_segments_per_domain[d] :
        segment => {
          subnet_id         = local.cce_subnet_ids_by_domain[d][segment]
          availability_zone = local.cce_az_by_domain[d][segment]
          flavor_id         = try(var.node_pool_flavor_overrides["${d}/${segment}"], var.node_pool_flavor_id)
          node_count        = var.node_pool_initial_node_count
          name_suffix       = segment
        }
        } : {
        fallback = {
          subnet_id   = local.network_out.network_subnet_ids[d]
          flavor_id   = try(var.node_pool_flavor_overrides["${d}/fallback"], var.node_pool_flavor_id)
          node_count  = var.node_pool_initial_node_count
          name_suffix = "fallback"
        }
      }
    }
  }
}
