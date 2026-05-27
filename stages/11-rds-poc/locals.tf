locals {
  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = "shared"
    region      = var.region
    domain      = "rds-poc"
    owner       = var.owner
    cost_center = var.cost_center
    stage       = "11-rds-poc"
  }

  vpc_id = data.terraform_remote_state.network.outputs.network_vpc_ids[var.rds_network_domain]

  subnet_id = coalesce(
    var.rds_subnet_id,
    data.terraform_remote_state.network.outputs.network_subnet_ids[var.rds_network_domain]
  )

  subnet_availability_zone = data.terraform_remote_state.network.outputs.network_subnet_availability_zones[var.rds_network_domain]

  vpc_cidr = data.terraform_remote_state.network.outputs.network_vpc_cidrs[var.rds_network_domain]

  rds_client_cidr_effective = var.rds_client_cidr != "" ? var.rds_client_cidr : local.vpc_cidr

  rds_mysql_peer_vpc_cidrs = compact([
    for d in var.rds_mysql_client_peer_domains :
    data.terraform_remote_state.network.outputs.network_vpc_cidrs[d]
  ])

  # One ingress rule per CIDR (Huawei SG); include VPC + explicit CIDRs + peer VPC CIDRs from 03-network keys.
  rds_mysql_ingress_cidrs = distinct(compact(concat(
    [local.rds_client_cidr_effective],
    var.rds_mysql_extra_client_cidrs,
    local.rds_mysql_peer_vpc_cidrs
  )))

  resolved_enterprise_project_id = coalesce(
    var.enterprise_project_id != "" && var.enterprise_project_id != "0" ? var.enterprise_project_id : null,
    var.enterprise_project_id == "0" ? data.huaweicloud_enterprise_project.default_eps.id : null,
    var.enterprise_project_name != null ? try(data.huaweicloud_enterprise_project.by_name[0].id, null) : null,
    data.huaweicloud_enterprise_project.default_eps.id
  )

  rds_flavor_effective = var.rds_flavor != "" ? var.rds_flavor : try(data.huaweicloud_rds_flavors.poc[0].flavors[0].name, null)

  # RDS create API rejects non-UUID enterprise_project_id (e.g. literal "0" from EPS data source).
  # Omit attribute when not a UUID so the instance uses account default EPS.
  rds_enterprise_project_id = can(regex(
    "^[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}$",
    local.resolved_enterprise_project_id
  )) ? local.resolved_enterprise_project_id : null
}
