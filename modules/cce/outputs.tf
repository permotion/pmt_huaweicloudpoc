output "cluster_ids" {
  description = "CCE cluster IDs by domain."
  value       = { for k, v in huaweicloud_cce_cluster.domain : k => v.id }
}

output "node_pool_ids" {
  description = "CCE node pool IDs grouped by domain."
  value = {
    for domain in keys(var.cluster_domains) :
    domain => {
      for pool_key in keys(var.cluster_domains[domain].node_pools) :
      pool_key => huaweicloud_cce_node_pool.domain["${domain}/${pool_key}"].id
    }
  }
}
