data "huaweicloud_availability_zones" "zones" {}

resource "huaweicloud_cce_cluster" "domain" {
  for_each = var.cluster_domains

  name                   = local.cluster_names[each.key]
  cluster_type           = "VirtualMachine"
  flavor_id              = var.cluster_flavor_id
  cluster_version        = var.cluster_version
  vpc_id                 = each.value.vpc_id
  subnet_id              = each.value.cluster_subnet_id
  container_network_type = var.container_network_type
  authentication_mode    = var.authentication_mode
}

resource "huaweicloud_cce_node_pool" "domain" {
  for_each = local.node_pools_flat

  cluster_id         = huaweicloud_cce_cluster.domain[each.value.domain].id
  name               = local.node_pool_names[each.key]
  flavor_id          = each.value.flavor_id
  os                 = var.node_pool_os
  key_pair           = var.node_pool_key_pair
  password           = var.node_pool_password
  initial_node_count = each.value.node_count
  subnet_id          = each.value.subnet_id
  availability_zone  = coalesce(each.value.availability_zone, data.huaweicloud_availability_zones.zones.names[0])
  runtime            = var.node_pool_runtime
  type               = "vm"

  root_volume {
    size       = var.node_pool_root_volume_size
    volumetype = var.node_pool_root_volume_type
  }

  data_volumes {
    size       = var.node_pool_data_volume_size
    volumetype = var.node_pool_data_volume_type
  }
}
