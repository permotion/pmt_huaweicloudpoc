module "cce" {
  source = "../../modules/cce"

  org               = var.org
  region            = var.region
  tags              = local.global_tags
  cluster_flavor_id = var.cluster_flavor_id
  cluster_version   = var.cluster_version

  node_pool_os               = var.node_pool_os
  node_pool_key_pair         = var.node_pool_key_pair
  node_pool_password         = var.node_pool_password
  node_pool_data_volume_type = var.node_pool_data_volume_type
  node_pool_data_volume_size = var.node_pool_data_volume_size

  cluster_domains = local.cluster_domains
}
