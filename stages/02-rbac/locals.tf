locals {
  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = var.environment
    region      = var.region
    domain      = "iam"
    owner       = var.owner
    cost_center = var.cost_center
  }
}
