module "network" {
  source = "../../modules/network"

  org             = var.org
  region          = var.region
  network_domains = var.network_domains
  tags            = local.global_tags
}
