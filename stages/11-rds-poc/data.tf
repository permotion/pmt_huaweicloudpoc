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

data "huaweicloud_enterprise_project" "default_eps" {
  id = "0"
}

data "huaweicloud_enterprise_project" "by_name" {
  count = var.enterprise_project_name != null ? 1 : 0
  name  = var.enterprise_project_name
}

data "huaweicloud_rds_flavors" "poc" {
  count = var.rds_flavor == "" ? 1 : 0

  db_type           = "MySQL"
  db_version        = var.rds_mysql_version
  instance_mode     = var.rds_instance_mode
  vcpus             = var.rds_flavor_vcpus
  memory            = var.rds_flavor_memory
  availability_zone = local.subnet_availability_zone
}
