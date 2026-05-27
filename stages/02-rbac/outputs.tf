output "iam_role_names" {
  description = "Role names returned by IAM module."
  value       = module.iam.role_names
}
