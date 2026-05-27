data "huaweicloud_vpc_subnet" "lb" {
  id = var.subnet_lb_id
}

data "huaweicloud_vpc_subnet" "ecs" {
  id = var.subnet_ecs_id
}

data "huaweicloud_images_image" "ecs" {
  name        = var.image_name
  visibility  = var.image_visibility
  most_recent = true
}

data "huaweicloud_compute_flavors" "smallest" {
  count = var.flavor_id == "" ? 1 : 0

  availability_zone = data.huaweicloud_vpc_subnet.ecs.availability_zone
  cpu_core_count    = var.flavor_min_cpu
  memory_size       = var.flavor_min_memory_gb
}

locals {
  image_id  = data.huaweicloud_images_image.ecs.id
  flavor_id = var.flavor_id != "" ? var.flavor_id : data.huaweicloud_compute_flavors.smallest[0].flavors[0].id
  lb_vip_subnet_id = coalesce(
    try(data.huaweicloud_vpc_subnet.lb.ipv4_subnet_id, null),
    data.huaweicloud_vpc_subnet.lb.id
  )
  ecs_member_subnet_id = coalesce(
    try(data.huaweicloud_vpc_subnet.ecs.ipv4_subnet_id, null),
    data.huaweicloud_vpc_subnet.ecs.id
  )
}

resource "huaweicloud_networking_secgroup" "backend" {
  name                 = "${var.name_prefix}-ecs-sg"
  delete_default_rules = true
}

resource "huaweicloud_networking_secgroup_rule" "backend_egress" {
  security_group_id = huaweicloud_networking_secgroup.backend.id
  direction         = "egress"
  ethertype         = "IPv4"
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_networking_secgroup_rule" "backend_http_elb_plane" {
  security_group_id = huaweicloud_networking_secgroup.backend.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = var.elb_health_source_cidr
}

resource "huaweicloud_networking_secgroup_rule" "backend_http_vpc" {
  security_group_id = huaweicloud_networking_secgroup.backend.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = var.vpc_cidr
}

# Reemplazo de key pair in-place (KPS): Huawei necesita SSH desde el segmento de gestion.
resource "huaweicloud_networking_secgroup_rule" "backend_ssh_kps" {
  security_group_id = huaweicloud_networking_secgroup.backend.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.elb_health_source_cidr
}

# SSH desde la VPC (p. ej. bastion DMZ con ProxyJump); sin esto solo 22 desde 100.125.0.0/16.
resource "huaweicloud_networking_secgroup_rule" "backend_ssh_vpc" {
  security_group_id = huaweicloud_networking_secgroup.backend.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.vpc_cidr
}

resource "huaweicloud_compute_instance" "backend" {
  name               = "${var.name_prefix}-ecs"
  image_id           = local.image_id
  flavor_id          = local.flavor_id
  availability_zone  = data.huaweicloud_vpc_subnet.ecs.availability_zone
  key_pair           = var.key_pair
  security_group_ids = [huaweicloud_networking_secgroup.backend.id]
  user_data          = var.user_data != "" ? var.user_data : null

  system_disk_type = var.system_disk_type
  system_disk_size = var.system_disk_size

  network {
    uuid = var.subnet_ecs_id
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [key_pair]
  }
}

resource "huaweicloud_lb_loadbalancer" "this" {
  name          = "${var.name_prefix}-elb"
  vip_subnet_id = local.lb_vip_subnet_id
  tags          = var.tags
}

resource "huaweicloud_vpc_eip" "elb" {
  publicip {
    type = var.eip_publicip_type
  }

  bandwidth {
    name        = "${var.name_prefix}-elb-eip-bw"
    size        = var.eip_bandwidth_mbps
    share_type  = "PER"
    charge_mode = "traffic"
  }

  tags = var.tags
}

resource "huaweicloud_vpc_eipv3_associate" "elb" {
  publicip_id             = huaweicloud_vpc_eip.elb.id
  associate_instance_type = "ELB"
  associate_instance_id   = huaweicloud_lb_loadbalancer.this.id
}

# Cambiar el nombre logico del recurso en Terraform (sin bloque moved) fuerza
# destroy+create en la API; arregla el drift donde el pool queda con listener_id
# y el listener con default_pool_id null sin diff en updates.
resource "huaweicloud_lb_pool" "backend_http" {
  loadbalancer_id = huaweicloud_lb_loadbalancer.this.id
  listener_id     = null
  name            = "${var.name_prefix}-pool-http"
  protocol        = "HTTP"
  lb_method       = "ROUND_ROBIN"
}

resource "huaweicloud_lb_listener" "port_80" {
  loadbalancer_id = huaweicloud_lb_loadbalancer.this.id
  name            = "${var.name_prefix}-l80"
  protocol        = "HTTP"
  protocol_port   = 80
  default_pool_id = huaweicloud_lb_pool.backend_http.id
}

resource "huaweicloud_lb_monitor" "http_check" {
  pool_id     = huaweicloud_lb_pool.backend_http.id
  name        = "${var.name_prefix}-hc"
  type        = "HTTP"
  delay       = 10
  timeout     = 5
  max_retries = 3
  url_path    = "/"

  depends_on = [
    huaweicloud_networking_secgroup_rule.backend_http_elb_plane,
    huaweicloud_networking_secgroup_rule.backend_http_vpc,
  ]
}

resource "huaweicloud_lb_member" "backend" {
  pool_id       = huaweicloud_lb_pool.backend_http.id
  address       = huaweicloud_compute_instance.backend.network[0].fixed_ip_v4
  protocol_port = 80
  subnet_id     = local.ecs_member_subnet_id

  depends_on = [
    huaweicloud_compute_instance.backend,
    huaweicloud_lb_monitor.http_check,
  ]
}
