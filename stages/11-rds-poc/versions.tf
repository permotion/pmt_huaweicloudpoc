terraform {
  required_version = ">= 1.6.0"
  backend "s3" {}

  required_providers {
    huaweicloud = {
      source  = "huaweicloud/huaweicloud"
      version = "~> 1.91"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}
