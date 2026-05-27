output "elb_public_ip" {
  value       = huaweicloud_vpc_eip.elb.address
  description = "EIP asociada al balanceador compartido."
}

output "http_url" {
  value = "http://${huaweicloud_vpc_eip.elb.address}/"
}

output "backend_instance_id" {
  value = huaweicloud_compute_instance.backend.id
}

output "backend_private_ip" {
  value = try(huaweicloud_compute_instance.backend.network[0].fixed_ip_v4, null)
}

output "loadbalancer_id" {
  value = huaweicloud_lb_loadbalancer.this.id
}
