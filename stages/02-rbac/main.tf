module "iam" {
  source = "../../modules/iam"

  org         = var.org
  environment = var.environment
  region      = var.region

  tenant_namespaces = var.tenant_namespaces
  group_members     = var.group_members
  group_member_ids  = var.group_member_ids
  user_full_names   = var.user_full_names
  create_users      = var.create_users
  domain_id         = var.domain_id
  project_ids       = var.project_ids
  tags              = local.global_tags
}
