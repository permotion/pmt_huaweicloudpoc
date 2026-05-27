locals {
  name_prefix = join("-", [
    var.org,
    var.region,
    var.environment,
    var.domain
  ])

  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = var.environment
    region      = var.region
    domain      = var.domain
    owner       = var.owner
    cost_center = var.cost_center
  }
}
