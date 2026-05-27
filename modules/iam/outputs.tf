output "role_names" {
  description = "Canonical role names for admin/developer/readonly."
  value       = local.role_names
}

output "tenant_namespaces" {
  description = "Tenant namespaces received by the module."
  value       = var.tenant_namespaces
}

output "group_members" {
  description = "IAM usernames mapped per profile."
  value       = var.group_members
}

output "managed_user_ids" {
  description = "IAM user IDs created by Terraform when create_users is enabled."
  value       = { for username, user in huaweicloud_identity_user.managed : username => user.id }
}

output "group_ids" {
  description = "IAM group IDs by profile."
  value       = { for k, v in huaweicloud_identity_group.roles : k => v.id }
}

output "policy_ids" {
  description = "Custom policy IDs by profile."
  value       = { for k, v in huaweicloud_identity_role.custom : k => v.id }
}

output "project_role_assignments" {
  description = "Project-level role assignments created by this module."
  value = {
    for k, v in huaweicloud_identity_group_role_assignment.project :
    k => {
      group_id   = v.group_id
      role_id    = v.role_id
      project_id = v.project_id
    }
  }
}

output "metadata" {
  description = "IAM module metadata for audits and downstream stages."
  value       = local.metadata
}
