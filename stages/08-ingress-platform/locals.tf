locals {
  global_tags = {
    org         = upper(var.org)
    managed_by  = "terraform"
    environment = "shared"
    region      = var.region
    domain      = "ingress-platform"
    owner       = var.owner
    cost_center = var.cost_center
    stage       = "08-ingress-platform"
  }

  domains_effective = toset(var.ingress_domains)

  cce_subnet_ids_by_domain = data.terraform_remote_state.cce_subnets.outputs.cce_subnet_ids_by_domain

  ingress_elb_segment_by_domain = {
    for d in local.domains_effective :
    d => lookup(var.ingress_elb_subnet_segment_by_domain, d, var.default_ingress_elb_subnet_segment)
  }
}
