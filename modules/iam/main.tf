resource "huaweicloud_identity_group" "roles" {
  for_each = local.role_names

  name        = each.value
  description = "IAM group for ${each.key} profile (${var.environment}/${var.region})."
}

resource "huaweicloud_identity_role" "custom" {
  for_each = local.policy_names

  # AX means custom policy in Huawei Cloud IAM.
  type        = "AX"
  name        = each.value
  description = "Custom ${each.key} policy managed by Terraform."
  policy      = jsonencode(local.role_policies[each.key])
}

resource "huaweicloud_identity_group_role_assignment" "project" {
  for_each = local.group_role_project_bindings

  group_id   = huaweicloud_identity_group.roles[each.value.group_role].id
  role_id    = huaweicloud_identity_role.custom[each.value.policy_key].id
  project_id = each.value.project_id
}

resource "random_password" "user_initial" {
  for_each = var.create_users ? local.all_usernames_to_create : toset([])

  length           = 20
  special          = true
  override_special = "!@#%^*_-+=?"
}

resource "huaweicloud_identity_user" "managed" {
  for_each = var.create_users ? local.all_usernames_to_create : toset([])

  name        = each.value
  description = lookup(var.user_full_names, each.value, each.value)
  password    = random_password.user_initial[each.key].result
  enabled     = true
}

resource "huaweicloud_identity_group_membership" "roles" {
  for_each = local.membership_roles_enabled

  group = huaweicloud_identity_group.roles[each.key].id
  users = local.effective_group_member_ids_by_role[each.key]
}
