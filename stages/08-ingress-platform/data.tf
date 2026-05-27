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

data "terraform_remote_state" "cce_subnets" {
  backend = "s3"

  config = {
    bucket = var.remote_state_bucket
    key    = var.cce_subnets_state_key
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

data "huaweicloud_vpc_subnet" "ingress_elb_subnet" {
  for_each = {
    for d in var.ingress_domains :
    d => data.terraform_remote_state.cce_subnets.outputs.cce_subnet_ids_by_domain[d][lookup(var.ingress_elb_subnet_segment_by_domain, d, var.default_ingress_elb_subnet_segment)]
  }

  id = each.value
}
