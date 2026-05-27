# Module: network

Modulo reutilizable para crear VPC, subredes y componentes base de red.

## Responsabilidad

- Crear VPC por dominio.
- Crear subredes por AZ.
- Exponer outputs para consumo por CCE.

## Recursos implementados

- `huaweicloud_vpc` por dominio (`network_domains`).
- `huaweicloud_vpc_subnet` por dominio.
- Outputs:
  - `vpc_ids`
  - `subnet_ids`
  - `vpc_cidrs`
  - `subnet_cidrs`
  - `subnet_gateway_ips`
