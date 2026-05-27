# Modulo `dmz-subnets`

Crea subredes adicionales (`huaweicloud_vpc_subnet`) en VPCs existentes, tipicamente despues del stage `03-network`.

## Entradas

- `availability_zone`: AZ comun para todas las subredes extra (ej. `eu-west-101a`).
- `extra_subnets_by_domain`: por cada dominio, `vpc_id` + mapa de subredes logicas (`cidr`, `gateway_ip`).

## Salidas

- `subnet_ids_by_domain`, `subnet_cidrs_by_domain`, `subnet_availability_zones_by_domain`

## Notas

- Los CIDR deben estar contenidos en la VPC y no solaparse con otras subredes de la misma VPC.
