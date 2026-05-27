# Backend config for Huawei OBS using Terraform S3 backend compatibility mode.

bucket = "<YOUR_OBS_BUCKET>"
key    = "foundation/global/terraform.tfstate"
region = "us-east-1"

endpoints = {
  s3 = "https://obs.eu-west-101.myhuaweicloud.eu"
}

# Compatibility flags for non-AWS S3 implementations.
skip_region_validation      = true
skip_credentials_validation = true
skip_metadata_api_check     = true
skip_requesting_account_id  = true
use_path_style              = true
skip_s3_checksum            = true

# Locking note: if your Terraform version/backend does not support lockfile in
# S3 backend config, keep this file without lock args and use an external
# locking strategy (e.g. Terraform Cloud) for concurrent runs.
