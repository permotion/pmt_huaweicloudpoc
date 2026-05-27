module "dmz_subnets" {
  source = "../../modules/dmz-subnets"

  org                     = var.org
  region                  = var.region
  availability_zone       = var.availability_zone
  extra_subnets_by_domain = local.extra_subnets_by_domain
  tags                    = local.global_tags
}
