locals {
  role_names = {
    admin     = "${var.org}-${var.region}-${var.environment}-admin"
    developer = "${var.org}-${var.region}-${var.environment}-developer"
    readonly  = "${var.org}-${var.region}-${var.environment}-readonly"
  }

  policy_names = {
    admin          = "${local.role_names.admin}-policy"
    developer_dev  = "${local.role_names.developer}-dev-policy"
    developer_prod = "${local.role_names.developer}-prod-policy"
    readonly       = "${local.role_names.readonly}-policy"
  }

  metadata = {
    org         = var.org
    environment = var.environment
    region      = var.region
    roles       = keys(local.role_names)
    tags        = var.tags
  }

  project_ids_all = distinct(compact(values(var.project_ids)))
  project_ids_dev = compact([
    lookup(var.project_ids, "eu_dev", "")
  ])
  project_ids_prod = distinct(compact([
    lookup(var.project_ids, "eu_prod", ""),
    lookup(var.project_ids, "us_prod", "")
  ]))

  group_member_usernames = {
    admin     = lookup(var.group_members, "admin", [])
    developer = lookup(var.group_members, "developer", [])
    readonly  = lookup(var.group_members, "readonly", [])
  }

  group_member_ids_by_role = {
    admin     = lookup(var.group_member_ids, "admin", [])
    developer = lookup(var.group_member_ids, "developer", [])
    readonly  = lookup(var.group_member_ids, "readonly", [])
  }

  all_usernames_to_create = toset(distinct(flatten(values(local.group_member_usernames))))

  effective_group_member_ids_by_role = var.create_users ? {
    for role, usernames in local.group_member_usernames :
    role => compact([
      for username in usernames :
      try(huaweicloud_identity_user.managed[username].id, "")
    ])
    } : {
    for role, ids in local.group_member_ids_by_role :
    role => ids
  }

  membership_roles_enabled = var.create_users ? {
    for role, usernames in local.group_member_usernames :
    role => true if length(usernames) > 0
    } : {
    for role, ids in local.group_member_ids_by_role :
    role => true if length(ids) > 0
  }

  # Project-level IAM assignments.
  group_role_project_bindings = merge(
    {
      for idx, project_id in local.project_ids_all :
      "admin-${idx}" => {
        group_role = "admin"
        policy_key = "admin"
        project_id = project_id
      }
    },
    {
      for idx, project_id in local.project_ids_dev :
      "developer-dev-${idx}" => {
        group_role = "developer"
        policy_key = "developer_dev"
        project_id = project_id
      }
    },
    {
      for idx, project_id in local.project_ids_prod :
      "developer-prod-${idx}" => {
        group_role = "developer"
        policy_key = "developer_prod"
        project_id = project_id
      }
    },
    {
      for idx, project_id in local.project_ids_all :
      "readonly-${idx}" => {
        group_role = "readonly"
        policy_key = "readonly"
        project_id = project_id
      }
    }
  )

  role_policy_files = {
    admin          = "${path.module}/tpl/admin.json.tftpl"
    developer_dev  = "${path.module}/tpl/developer_dev.json.tftpl"
    developer_prod = "${path.module}/tpl/developer_prod.json.tftpl"
    readonly       = "${path.module}/tpl/readonly.json.tftpl"
  }

  role_policies = {
    for key, file_path in local.role_policy_files :
    key => jsondecode(templatefile(file_path, {}))
  }
}
