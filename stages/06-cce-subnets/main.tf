module "cce_subnets" {
  source = "../../modules/cce-subnets"

  org                       = var.org
  region                    = var.region
  default_availability_zone = var.default_availability_zone
  cce_subnets_by_domain     = local.cce_subnets_by_domain
  tags                      = local.global_tags
}
