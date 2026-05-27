check "rds_network_domain_exists" {
  assert {
    condition     = contains(keys(data.terraform_remote_state.network.outputs.network_vpc_ids), var.rds_network_domain)
    error_message = "rds_network_domain must exist in 03-network output network_vpc_ids."
  }
}

check "rds_flavor_resolved" {
  assert {
    condition     = local.rds_flavor_effective != null && local.rds_flavor_effective != ""
    error_message = "Set rds_flavor in tfvars or ensure data.huaweicloud_rds_flavors returns at least one flavor for MySQL, instance_mode, vcpus/memory, and subnet AZ."
  }
}

check "rds_mysql_peer_domains_exist" {
  assert {
    condition = alltrue([
      for d in var.rds_mysql_client_peer_domains :
      contains(keys(data.terraform_remote_state.network.outputs.network_vpc_cidrs), d)
    ])
    error_message = "Each rds_mysql_client_peer_domains entry must exist in 03-network output network_vpc_cidrs (same state as network_state_key)."
  }
}

resource "huaweicloud_networking_secgroup" "rds_poc" {
  name                 = "${var.org}-${var.region}-rds-poc-sg"
  delete_default_rules = true
}

resource "huaweicloud_networking_secgroup_rule" "rds_egress_ipv4" {
  security_group_id = huaweicloud_networking_secgroup.rds_poc.id
  direction         = "egress"
  ethertype         = "IPv4"
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_networking_secgroup_rule" "rds_ingress_mysql" {
  for_each = toset(local.rds_mysql_ingress_cidrs)

  security_group_id = huaweicloud_networking_secgroup.rds_poc.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = var.rds_port
  port_range_max    = var.rds_port
  remote_ip_prefix  = each.value
}

resource "random_password" "rds_admin" {
  count = var.rds_admin_password == "" ? 1 : 0

  length           = 16
  special          = true
  override_special = "!@%^*-_=+"
}

resource "huaweicloud_rds_instance" "poc" {
  name                  = "${var.org}-${var.region}-rds-poc-mysql"
  flavor                = local.rds_flavor_effective
  vpc_id                = local.vpc_id
  subnet_id             = local.subnet_id
  security_group_id     = huaweicloud_networking_secgroup.rds_poc.id
  availability_zone     = [local.subnet_availability_zone]
  enterprise_project_id = local.rds_enterprise_project_id
  time_zone             = var.rds_time_zone

  description = "PoC MySQL RDS for platform validation"

  db {
    type     = "MySQL"
    version  = var.rds_mysql_version
    port     = var.rds_port
    password = var.rds_admin_password != "" ? var.rds_admin_password : random_password.rds_admin[0].result
  }

  volume {
    size = var.rds_volume_size_gb
    type = var.rds_volume_type
  }

  backup_strategy {
    start_time = var.rds_backup_start_time
    keep_days  = var.rds_backup_keep_days
  }

  tags = merge(local.global_tags, {
    role = "rds-poc-mysql"
  })
}
