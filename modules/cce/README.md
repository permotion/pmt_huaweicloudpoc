# Module: cce

Modulo reutilizable para crear clusters CCE y node pools iniciales.

## Responsabilidad

- Crear cluster CCE por region/entorno.
- Asociar red y subredes.
- Exponer outputs para integracion con namespaces.

## Recursos implementados (MVP)

- `huaweicloud_cce_cluster` por dominio (`cluster_domains`).
- `huaweicloud_cce_node_pool` por dominio **y por pool** (por ejemplo un pool por segmento/AZ de stage 06).
- `data.huaweicloud_availability_zones` para seleccionar una AZ inicial.

## Variables principales

- `cluster_domains`: mapa por dominio con `vpc_id`, `cluster_subnet_id` y `node_pools` (mapa por pool con `subnet_id`, `availability_zone`, `flavor_id`, `node_count`).
- `cluster_flavor_id`: flavor del plano de control CCE.
- `cluster_version`: version de Kubernetes del cluster.
- `container_network_type`: por defecto `overlay_l2`.
- `authentication_mode`: por defecto `rbac`.
- `node_pool_os`, `node_pool_runtime`, volumenes root.

## Outputs

- `cluster_ids`
- `node_pool_ids` (agrupado por dominio y clave de pool)
