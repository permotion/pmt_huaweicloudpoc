variable "org" {
  description = "Organization short name."
  type        = string
}

variable "region" {
  description = "Huawei Cloud region code."
  type        = string
}

variable "network_domains" {
  description = "Network domains keyed by logical name."
  type = map(object({
    cidr_block        = string
    gateway_ip        = string
    subnet_cidr       = string
    availability_zone = string
  }))
}

variable "tags" {
  description = "Common tags to apply to network resources."
  type        = map(string)
  default     = {}
}
