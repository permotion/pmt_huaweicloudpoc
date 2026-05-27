# State dedicated to CCE cluster us-prod.

bucket  = "<YOUR_OBS_BUCKET>"
key     = "cce/us/prod/terraform.tfstate"
region  = "us-east-1"
profile = "huawei"

endpoints = {
  s3 = "https://obs.us-southeast-1.myhuaweicloud.com"
}

skip_region_validation      = true
skip_credentials_validation = true
skip_metadata_api_check     = true
skip_requesting_account_id  = true
use_path_style              = true
skip_s3_checksum            = true
