check "nat_domains_subset_of_dmz_segments" {
  assert {
    condition = !var.enable_nat_gateway || alltrue([
      for d in local.nat_domains_effective : contains(keys(var.dmz_segments), d)
    ])
    error_message = "nat_gateway_domains debe ser subconjunto de las claves de dmz_segments."
  }
}

check "nat_gateway_subnet_segment_exists" {
  assert {
    condition = !var.enable_nat_gateway || alltrue([
      for d in local.nat_domains_effective :
      contains(keys(var.dmz_segments[d]), var.nat_gateway_subnet_segment)
    ])
    error_message = "Cada dominio NAT debe definir el segmento nat_gateway_subnet_segment (${var.nat_gateway_subnet_segment}) en dmz_segments."
  }
}
