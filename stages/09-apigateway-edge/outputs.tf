output "enterprise_project_id_resolved" {
  description = "Enterprise Project ID applied to APIG (explicit tfvars, lookup by name via EPS API, or default EPS)."
  value       = local.resolved_enterprise_project_id
}

output "apig_instance_id" {
  description = "Dedicated APIG instance ID."
  value       = huaweicloud_apig_instance.edge.id
}

output "apig_ingress_public_address" {
  description = "Ingress EIP of the dedicated APIG instance (public clients call this address)."
  value       = huaweicloud_apig_instance.edge.ingress_address
}

output "apig_vpc_ingress_address" {
  description = "Private ingress address of APIG inside the VPC."
  value       = huaweicloud_apig_instance.edge.vpc_ingress_address
}

output "apig_demo_invoke_hint" {
  description = "Demo API uses DEFAULT group + scoped env name: send Header X-Stage = x_stage_env_name on IP invokes; EIP only works where network permits."
  value = {
    vpc_ingress_ip          = huaweicloud_apig_instance.edge.vpc_ingress_address
    ingress_eip             = huaweicloud_apig_instance.edge.ingress_address
    path                    = var.backend_demo_path
    x_stage_env_name        = local.apig_environment_name_effective
    default_group_sl_domain = try(local.apig_default_group.sl_domain, null)
  }
}

output "apig_demo_browser_url" {
  description = "Browser-friendly demo URL without X-Stage (published in native RELEASE env when available)."
  value       = try("http://${huaweicloud_apig_instance.edge.ingress_address}${var.backend_demo_path}", null)
}

output "apig_backend_target" {
  description = "Effective backend target forwarded by APIG (private ELB VIP + port + Host header)."
  value = {
    backend_address = local.backend_address
    host_header     = var.backend_host_header
  }
}

output "apig_environment_id" {
  description = "Published APIG environment ID."
  value       = huaweicloud_apig_environment.release.id
}

output "apig_environment_name" {
  description = "APIG environment name in Huawei Cloud (local.apig_environment_name_effective; avoids default env name collision)."
  value       = local.apig_environment_name_effective
}

output "apig_demo_api_id" {
  description = "ID of the demo API resource."
  value       = huaweicloud_apig_api.demo_http.id
}

output "apig_ms_core_api_id" {
  description = "ID of the ms-core API (when enable_ms_core_api)."
  value       = try(huaweicloud_apig_api.ms_core_http[0].id, null)
}

output "apig_ms_core_invoke_hint" {
  description = "Invoke ms-core via dedicated APIG EIP (DEFAULT group, security NONE)."
  value = var.enable_ms_core_api ? {
    ingress_eip      = huaweicloud_apig_instance.edge.ingress_address
    path_prefix      = var.ms_core_public_path
    host_to_ingress  = var.ms_core_backend_host_header
    x_stage_env_name = local.apig_environment_name_effective
    example_health   = "http://${huaweicloud_apig_instance.edge.ingress_address}${var.ms_core_public_path}/actuator/health"
  } : null
}

output "apig_ms_core_browser_url" {
  description = "Health URL without X-Stage when published in native RELEASE."
  value = var.enable_ms_core_api && local.native_release_environment_id != null ? try(
    "http://${huaweicloud_apig_instance.edge.ingress_address}${var.ms_core_public_path}/actuator/health",
    null
  ) : null
}
