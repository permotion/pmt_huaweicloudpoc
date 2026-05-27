check "network_domain_exists" {
  assert {
    condition     = contains(keys(data.terraform_remote_state.network.outputs.network_vpc_ids), var.apig_network_domain)
    error_message = "apig_network_domain must exist in 03-network output network_vpc_ids."
  }
}

check "ingress_domain_exists" {
  assert {
    condition = contains(
      keys(data.terraform_remote_state.ingress_platform.outputs.ingress_private_elb_vips_by_domain),
      var.ingress_domain
    )
    error_message = "ingress_domain must exist in 08 output ingress_private_elb_vips_by_domain."
  }
}

check "apig_default_group_exists" {
  assert {
    condition = length([
      for g in data.huaweicloud_apig_groups.instance_groups.groups : g.id
      if try(g.is_default, 0) == 1
    ]) == 1
    error_message = "Dedicated APIG must expose exactly one DEFAULT API group (created with the instance) for IP-based API calls; see Huawei dedicated APIG user guide."
  }
}

resource "huaweicloud_networking_secgroup" "apig_edge" {
  name                 = "${var.org}-${var.region}-apig-edge-sg"
  delete_default_rules = true
}

resource "huaweicloud_networking_secgroup_rule" "apig_egress_ipv4" {
  security_group_id = huaweicloud_networking_secgroup.apig_edge.id
  direction         = "egress"
  ethertype         = "IPv4"
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_networking_secgroup_rule" "apig_ingress_http" {
  security_group_id = huaweicloud_networking_secgroup.apig_edge.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_networking_secgroup_rule" "apig_ingress_https" {
  security_group_id = huaweicloud_networking_secgroup.apig_edge.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 443
  port_range_max    = 443
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_apig_instance" "edge" {
  name                            = "${var.org}-${var.region}-apig-edge"
  edition                         = var.apig_edition
  vpc_id                          = local.vpc_id
  subnet_id                       = local.subnet_id_for_apig
  security_group_id               = huaweicloud_networking_secgroup.apig_edge.id
  bandwidth_size                  = var.apig_bandwidth_size
  ingress_bandwidth_size          = var.apig_ingress_bandwidth_size
  ingress_bandwidth_charging_mode = var.apig_ingress_bandwidth_charging_mode
  # APIG rejects descriptions containing angle brackets; avoid "->" (includes ">").
  description = "Dedicated APIG edge proxy to private ingress ELB"

  enterprise_project_id = local.resolved_enterprise_project_id

  availability_zones = local.apig_availability_zones

  tags = merge(local.global_tags, {
    role = "apig-dedicated-edge"
  })
}

resource "huaweicloud_apig_environment" "release" {
  instance_id = huaweicloud_apig_instance.edge.id
  name        = local.apig_environment_name_effective
  description = "Release environment for published APIs"
}

resource "huaweicloud_apig_group" "edge" {
  instance_id = huaweicloud_apig_instance.edge.id
  name        = "${var.org}-edge-${var.apig_network_domain}"
  description = "Edge API group for private ingress ELB stage 08"

  environment {
    environment_id = huaweicloud_apig_environment.release.id
    variable {
      name  = "INGRESS_DOMAIN"
      value = var.ingress_domain
    }
  }
}

# Huawei provider: web.backend_address and web.host_header cannot both be set.
# Use a VPC channel (IP member = private ELB VIP) plus host_header for Ingress routing.
resource "huaweicloud_apig_channel" "ingress_elb" {
  instance_id      = huaweicloud_apig_instance.edge.id
  name             = "${var.org}-ch-ingress-elb-${var.ingress_domain}"
  port             = var.backend_http_port
  balance_strategy = 1
  member_type      = "ip"
  type             = "builtin"

  member {
    host   = local.private_elb_vip
    weight = 100
  }

  health_check {
    protocol           = "TCP"
    threshold_normal   = 2
    threshold_abnormal = 5
    interval           = 10
    timeout            = 5
    port               = var.backend_http_port
  }
}

resource "huaweicloud_apig_api" "demo_http" {
  instance_id             = huaweicloud_apig_instance.edge.id
  group_id                = local.apig_default_group_id
  type                    = "Public"
  name                    = "${var.org}-demo-whoami-http"
  description             = "Proxy to ingress demo (adjust paths to match your Ingress rules)"
  request_protocol        = "HTTP"
  request_method          = "GET"
  request_path            = var.backend_demo_path
  security_authentication = "NONE"
  matching                = "Exact"

  web {
    path             = "/"
    vpc_channel_id   = huaweicloud_apig_channel.ingress_elb.id
    host_header      = var.backend_host_header
    request_method   = "GET"
    request_protocol = "HTTP"
    timeout          = 15000
  }
}

resource "huaweicloud_apig_api_publishment" "demo_http" {
  instance_id = huaweicloud_apig_instance.edge.id
  env_id      = huaweicloud_apig_environment.release.id
  api_id      = huaweicloud_apig_api.demo_http.id
}

resource "huaweicloud_apig_api_publishment" "demo_http_native_release" {
  count = local.native_release_environment_id != null ? 1 : 0

  instance_id = huaweicloud_apig_instance.edge.id
  env_id      = local.native_release_environment_id
  api_id      = huaweicloud_apig_api.demo_http.id
  description = "Browser-friendly publishment in native RELEASE env"
}

# ms-core (stage 13): MUST use DEFAULT API group + security NONE + dual publishment (same as whoami)
# so calls work on the dedicated instance EIP without App keys or group sl_domain.
resource "huaweicloud_apig_api" "ms_core_http" {
  count = var.enable_ms_core_api ? 1 : 0

  instance_id             = huaweicloud_apig_instance.edge.id
  group_id                = local.apig_default_group_id
  type                    = "Public"
  name                    = "${var.org}-ms-core-http"
  description             = "Proxy to ingress ms-core (optional: deploy your app and configure Ingress)"
  request_protocol        = "HTTP"
  request_method          = "GET"
  request_path            = var.ms_core_public_path
  security_authentication = "NONE"
  matching                = "Prefix"

  web {
    path             = var.ms_core_backend_web_path
    vpc_channel_id   = huaweicloud_apig_channel.ingress_elb.id
    host_header      = var.ms_core_backend_host_header
    request_method   = "GET"
    request_protocol = "HTTP"
    timeout          = 15000
  }
}

resource "huaweicloud_apig_api_publishment" "ms_core_http" {
  count = var.enable_ms_core_api ? 1 : 0

  instance_id = huaweicloud_apig_instance.edge.id
  env_id      = huaweicloud_apig_environment.release.id
  api_id      = huaweicloud_apig_api.ms_core_http[0].id
}

resource "huaweicloud_apig_api_publishment" "ms_core_http_native_release" {
  count = var.enable_ms_core_api && local.native_release_environment_id != null ? 1 : 0

  instance_id = huaweicloud_apig_instance.edge.id
  env_id      = local.native_release_environment_id
  api_id      = huaweicloud_apig_api.ms_core_http[0].id
  description = "Browser-friendly publishment in native RELEASE env (ms-core)"
}
