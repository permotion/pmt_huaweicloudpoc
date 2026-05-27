data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = var.remote_state_bucket
    key    = var.network_state_key
    region = var.remote_state_region

    endpoints = {
      s3 = var.remote_state_endpoint
    }

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_requesting_account_id  = true
    use_path_style              = true
    skip_s3_checksum            = true
  }
}

data "terraform_remote_state" "ingress_platform" {
  backend = "s3"

  config = {
    bucket = var.remote_state_bucket
    key    = var.ingress_platform_state_key
    region = var.remote_state_region

    endpoints = {
      s3 = var.remote_state_endpoint
    }

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_requesting_account_id  = true
    use_path_style              = true
    skip_s3_checksum            = true
  }
}

data "huaweicloud_availability_zones" "zones" {}

# EPS List API: default enterprise project (id "0" in Huawei docs).
data "huaweicloud_enterprise_project" "default_eps" {
  id = "0"
}

data "huaweicloud_enterprise_project" "by_name" {
  count = var.enterprise_project_name != null ? 1 : 0
  name  = var.enterprise_project_name
}

# List API groups on the instance to resolve the built-in DEFAULT group (required for invoke via instance VPC/EIP IP).
data "huaweicloud_apig_groups" "instance_groups" {
  instance_id = huaweicloud_apig_instance.edge.id
}

# Read all environments to optionally publish demo API in the native RELEASE env
# (allows browser invoke without sending X-Stage).
data "huaweicloud_apig_environments" "instance_envs" {
  instance_id = huaweicloud_apig_instance.edge.id
}
