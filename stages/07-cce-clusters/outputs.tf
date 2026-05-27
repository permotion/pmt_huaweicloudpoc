output "cce_cluster_ids" {
  description = "CCE cluster IDs by domain."
  value       = module.cce.cluster_ids
}

output "cce_node_pool_ids" {
  description = "CCE node pool IDs by domain."
  value       = module.cce.node_pool_ids
}

output "cce_integration_segments_used" {
  description = "Segment names picked per domain from 06-cce-subnets (sorted order). Empty list means fallback to 03 principal subnet."
  value       = local.cce_segments_per_domain
}
