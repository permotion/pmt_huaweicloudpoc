locals {
  vpc_names = {
    for domain, cfg in var.network_domains :
    domain => "${var.org}-${var.region}-${domain}-vpc"
  }

  subnet_names = {
    for domain, cfg in var.network_domains :
    domain => "${var.org}-${var.region}-${domain}-subnet-a"
  }
}
