locals {
  cluster_names = {
    for domain, cfg in var.cluster_domains :
    domain => "${var.org}-${var.region}-${domain}-cce"
  }

  node_pools_flat = merge([
    for domain, cfg in var.cluster_domains : {
      for pool_key, pool_cfg in cfg.node_pools : "${domain}/${pool_key}" => {
        domain            = domain
        pool_key          = pool_key
        subnet_id         = pool_cfg.subnet_id
        availability_zone = try(pool_cfg.availability_zone, null)
        flavor_id         = pool_cfg.flavor_id
        node_count        = pool_cfg.node_count
        name_suffix       = try(pool_cfg.name_suffix, pool_key)
      }
    }
  ]...)

  node_pool_names = {
    for k, pool in local.node_pools_flat :
    k => "${var.org}-${var.region}-${pool.domain}-nodes-${pool.name_suffix}"
  }
}
