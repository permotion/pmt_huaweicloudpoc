# Modulo `cce-subnets`

Crea subredes dedicadas a **nodos CCE** (`huaweicloud_vpc_subnet`) en VPCs ya definidas en `03-network`.

## Entradas

- `default_availability_zone`: AZ por defecto si el mapa no define `availability_zone` en un segmento.
- `cce_subnets_by_domain`: por dominio (`eu-dev`, `eu-prod`, …), `vpc_id` + mapa de segmentos (`cidr`, `gateway_ip`, opcional `availability_zone`).

## Salidas

- `subnet_ids_by_domain`, `subnet_cidrs_by_domain`, `subnet_availability_zones_by_domain`

## Notas

- Incluye **`versions.tf`** con `required_providers { huaweicloud { source = "huaweicloud/huaweicloud" } }` para que `terraform init` en el stage padre no intente `hashicorp/huaweicloud`.
- CIDRs disjuntos dentro de la VPC y respecto de subredes del 03 y del 04-dmz-subnets.
- Multi-AZ: un segmento por AZ (p. ej. `cce-101a`, `cce-101b`) con `availability_zone` explicita por segmento o `default_availability_zone` del modulo.
