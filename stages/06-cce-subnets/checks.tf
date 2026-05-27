check "cce_segments_reference_network_domains" {
  assert {
    condition = alltrue([
      for d in keys(var.cce_segments) :
      contains(keys(data.terraform_remote_state.network.outputs.network_vpc_ids), d)
    ])
    error_message = "cce_segments solo puede usar dominios definidos en el state de 03-network (mismas claves que network_domains)."
  }
}

check "cce_nat_domains_subset_of_cce_segments" {
  assert {
    condition = !var.enable_cce_nat_gateway || alltrue([
      for d in local.nat_domains_effective : contains(keys(var.cce_segments), d)
    ])
    error_message = "cce_nat_gateway_domains debe ser subconjunto de las claves de cce_segments."
  }
}

check "cce_nat_gateway_subnet_segment_exists" {
  assert {
    condition = !var.enable_cce_nat_gateway || alltrue([
      for d in local.nat_domains_effective :
      contains(keys(var.cce_segments[d]), var.cce_nat_gateway_subnet_segment)
    ])
    error_message = "Cada dominio NAT debe definir el segmento cce_nat_gateway_subnet_segment (${var.cce_nat_gateway_subnet_segment}) en cce_segments."
  }
}
