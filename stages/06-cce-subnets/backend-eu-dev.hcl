# State dedicado a subredes CCE en VPC eu-dev (aislado del apply de prod).

bucket  = "<YOUR_OBS_BUCKET>"
key     = "cce-subnets/eu/dev/terraform.tfstate"
region  = "us-east-1"
profile = "huawei"

endpoints = {
  s3 = "https://obs.eu-west-101.myhuaweicloud.eu"
}

skip_region_validation      = true
skip_credentials_validation = true
skip_metadata_api_check     = true
skip_requesting_account_id  = true
use_path_style              = true
skip_s3_checksum            = true
