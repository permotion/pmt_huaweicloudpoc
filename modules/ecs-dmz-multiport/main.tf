data "huaweicloud_vpc_subnet" "selected" {
  id = var.subnet_id
}

data "huaweicloud_images_image" "ecs" {
  name        = var.image_name
  visibility  = var.image_visibility
  most_recent = true
}

data "huaweicloud_compute_flavors" "smallest" {
  count = var.flavor_id == "" ? 1 : 0

  availability_zone = data.huaweicloud_vpc_subnet.selected.availability_zone
  cpu_core_count    = var.flavor_min_cpu
  memory_size       = var.flavor_min_memory_gb
}

locals {
  image_id  = data.huaweicloud_images_image.ecs.id
  flavor_id = var.flavor_id != "" ? var.flavor_id : data.huaweicloud_compute_flavors.smallest[0].flavors[0].id
}

resource "huaweicloud_networking_secgroup" "this" {
  name                 = "${var.name_prefix}-sg"
  delete_default_rules = true
}

resource "huaweicloud_networking_secgroup_rule" "egress_ipv4" {
  security_group_id = huaweicloud_networking_secgroup.this.id
  direction         = "egress"
  ethertype         = "IPv4"
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_networking_secgroup_rule" "ingress_ssh" {
  security_group_id = huaweicloud_networking_secgroup.this.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.allow_access_cidr
}

resource "huaweicloud_networking_secgroup_rule" "ingress_ssh_kps" {
  security_group_id = huaweicloud_networking_secgroup.this.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.kps_keypair_replace_cidr
}

resource "huaweicloud_networking_secgroup_rule" "ingress_http" {
  security_group_id = huaweicloud_networking_secgroup.this.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = var.allow_access_cidr
}

resource "huaweicloud_networking_secgroup_rule" "ingress_wireguard_udp" {
  security_group_id = huaweicloud_networking_secgroup.this.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "udp"
  port_range_min    = 51820
  port_range_max    = 51820
  remote_ip_prefix  = var.allow_access_cidr
}

resource "huaweicloud_networking_secgroup_rule" "ingress_wireguard_tcp" {
  count = var.open_wireguard_tcp_51820 ? 1 : 0

  security_group_id = huaweicloud_networking_secgroup.this.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 51820
  port_range_max    = 51820
  remote_ip_prefix  = var.allow_access_cidr
}

resource "huaweicloud_compute_instance" "this" {
  name               = "${var.name_prefix}-ecs"
  image_id           = local.image_id
  flavor_id          = local.flavor_id
  availability_zone  = data.huaweicloud_vpc_subnet.selected.availability_zone
  key_pair           = var.key_pair
  security_group_ids = [huaweicloud_networking_secgroup.this.id]
  user_data          = var.user_data != "" ? var.user_data : null

  system_disk_type = var.system_disk_type
  system_disk_size = var.system_disk_size

  network {
    uuid = var.subnet_id
  }

  tags = var.tags

  # El reemplazo in-place de key_pair (KPS) falla a menudo; la rotacion de clave
  # se hace recreando la ECS: terraform apply -replace='...huaweicloud_compute_instance.this'.
  lifecycle {
    ignore_changes = [key_pair]
  }
}

resource "huaweicloud_vpc_eip" "this" {
  count = var.associate_public_eip ? 1 : 0

  publicip {
    type = var.eip_publicip_type
  }

  bandwidth {
    name        = "${var.name_prefix}-eip-bw"
    size        = var.eip_bandwidth_mbps
    share_type  = "PER"
    charge_mode = "traffic"
  }

  tags = var.tags
}

resource "huaweicloud_compute_eip_associate" "this" {
  count = var.associate_public_eip ? 1 : 0

  public_ip   = huaweicloud_vpc_eip.this[0].address
  instance_id = huaweicloud_compute_instance.this.id
}
