locals {
  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = "shared"
    region      = var.region
    domain      = "apigateway-edge"
    owner       = var.owner
    cost_center = var.cost_center
    stage       = "09-apigateway-edge"
  }

  vpc_id = data.terraform_remote_state.network.outputs.network_vpc_ids[var.apig_network_domain]

  subnet_id_for_apig = coalesce(
    var.apig_subnet_id,
    data.terraform_remote_state.network.outputs.network_subnet_ids[var.apig_network_domain]
  )

  private_elb_vip = data.terraform_remote_state.ingress_platform.outputs.ingress_private_elb_vips_by_domain[var.ingress_domain]

  backend_address = format("%s:%d", local.private_elb_vip, var.backend_http_port)

  # Dedicated APIG requires at least two AZ names in several regions.
  apig_availability_zones = slice(data.huaweicloud_availability_zones.zones.names, 0, min(2, length(data.huaweicloud_availability_zones.zones.names)))

  # EPS: explicit UUID wins, else lookup by name (API), else default enterprise project from API (id "0").
  resolved_enterprise_project_id = coalesce(
    var.enterprise_project_id != "" && var.enterprise_project_id != "0" ? var.enterprise_project_id : null,
    var.enterprise_project_id == "0" ? data.huaweicloud_enterprise_project.default_eps.id : null,
    var.enterprise_project_name != null ? try(data.huaweicloud_enterprise_project.by_name[0].id, null) : null,
    data.huaweicloud_enterprise_project.default_eps.id
  )

  # Dedicated instances often ship with a default environment named "release"; a scoped name avoids APIG.3205 (name already exists).
  apig_environment_name_effective = substr(
    lower("${var.org}_${replace(var.apig_network_domain, "-", "_")}_${replace(var.apig_environment_name, "-", "_")}"),
    0,
    64
  )

  # Huawei: only APIs in the auto-created DEFAULT group are reachable via the gateway instance IP (VPC/EIP). Custom groups use the group sl_domain or other access modes.
  apig_default_group = one([
    for g in data.huaweicloud_apig_groups.instance_groups.groups : g
    if try(g.is_default, 0) == 1
  ])
  apig_default_group_id = local.apig_default_group.id

  native_release_environment_id = try(one([
    for e in data.huaweicloud_apig_environments.instance_envs.environments : e.id
    if lower(e.name) == "release"
  ]), null)
}
