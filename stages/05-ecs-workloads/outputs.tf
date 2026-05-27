output "dmz_host_public_url" {
  description = "HTTP directo a la ECS DMZ (si EIP y modulo activo)."
  value       = var.enable_dmz_multiport && var.dmz_associate_public_eip ? "http://${module.dmz_host[0].public_ipv4}/" : null
}

output "dmz_host_public_ip" {
  value = try(module.dmz_host[0].public_ipv4, null)
}

output "dmz_host_private_ip" {
  value = try(module.dmz_host[0].private_ipv4, null)
}

output "dmz_host_instance_id" {
  value = try(module.dmz_host[0].instance_id, null)
}

output "dmz_host_security_group_id" {
  value = try(module.dmz_host[0].security_group_id, null)
}

output "public_http_url" {
  description = "HTTP via EIP del ELB (si modulo activo)."
  value       = var.enable_elb_web ? module.web_demo[0].http_url : null
}

output "elb_public_ip" {
  value = try(module.web_demo[0].elb_public_ip, null)
}

output "elb_backend_private_ip" {
  value = try(module.web_demo[0].backend_private_ip, null)
}

output "elb_backend_instance_id" {
  value = try(module.web_demo[0].backend_instance_id, null)
}
