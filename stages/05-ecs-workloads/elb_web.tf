# Balanceador compartido (public-edge por defecto) + ECS backend.

module "web_demo" {
  count  = var.enable_elb_web ? 1 : 0
  source = "../../modules/ecs-http-behind-elb"

  name_prefix = "${var.org}-${var.network_domain}-elbweb"

  vpc_cidr      = local.vpc_cidr
  subnet_lb_id  = local.subnet_elb_lb
  subnet_ecs_id = local.subnet_elb_ecs
  key_pair   = var.ecs_key_pair
  image_name = var.ecs_image_name
  flavor_id  = var.ecs_flavor_id

  eip_bandwidth_mbps = var.elb_eip_bandwidth_mbps
  eip_publicip_type  = var.elb_eip_publicip_type

  user_data = local.cloud_init_elb
  tags      = local.global_tags
}
