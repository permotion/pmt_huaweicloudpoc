output "ingress_private_elb_ids_by_domain" {
  description = "Private ELB IDs per ingress domain."
  value       = { for d, lb in huaweicloud_lb_loadbalancer.private_ingress : d => lb.id }
}

output "ingress_private_elb_vips_by_domain" {
  description = "Private ELB VIP addresses per ingress domain."
  value       = { for d, lb in huaweicloud_lb_loadbalancer.private_ingress : d => lb.vip_address }
}

output "ingress_private_elb_subnet_segments_by_domain" {
  description = "Subnet segment used to place each ingress private ELB."
  value       = local.ingress_elb_segment_by_domain
}

output "ingress_k8s_service_annotations_by_domain" {
  description = "Ready-to-use annotations map values for ingress-nginx service patching."
  value = {
    for d, lb in huaweicloud_lb_loadbalancer.private_ingress :
    d => {
      "kubernetes.io/elb.id" = lb.id
    }
  }
}
