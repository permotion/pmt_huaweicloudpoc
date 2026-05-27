# ECS en subred DMZ (u otra del 04): SSH 22, HTTP 80, WireGuard UDP 51820.

module "dmz_host" {
  count  = var.enable_dmz_multiport ? 1 : 0
  source = "../../modules/ecs-dmz-multiport"

  name_prefix = "${var.org}-${var.network_domain}-dmzedge"
  subnet_id   = local.subnet_dmz_host

  key_pair   = var.ecs_key_pair
  image_name = var.ecs_image_name
  flavor_id  = var.ecs_flavor_id

  allow_access_cidr        = var.dmz_allow_access_cidr
  open_wireguard_tcp_51820 = var.dmz_open_wireguard_tcp_51820
  associate_public_eip     = var.dmz_associate_public_eip
  eip_bandwidth_mbps       = var.dmz_eip_bandwidth_mbps
  eip_publicip_type        = var.dmz_eip_publicip_type

  user_data = local.cloud_init_dmz
  tags      = local.global_tags
}
