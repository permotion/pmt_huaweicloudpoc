output "instance_id" {
  value = huaweicloud_compute_instance.this.id
}

output "private_ipv4" {
  value = try(huaweicloud_compute_instance.this.network[0].fixed_ip_v4, null)
}

output "public_ipv4" {
  value = try(huaweicloud_vpc_eip.this[0].address, null)
}

output "security_group_id" {
  value = huaweicloud_networking_secgroup.this.id
}
