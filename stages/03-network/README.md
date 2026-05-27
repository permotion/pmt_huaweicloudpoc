# Stage 03 - Network

## Indice

- [Objetivo](#objetivo)
- [Mapa de etapas](#mapa-unico-de-etapas-carpeta-vs-orden-logico)
- [Alcance](#alcance-funcional-de-este-stage)
- [Arquitectura implementada](#arquitectura-implementada)
- [Variables y convenciones](#variables-y-convenciones-usadas)
- [Autenticacion](#autenticacion-backend-obs-vs-provider-huaweicloud)
- [Peering entre VPCs](#peering-entre-vpcs-eu-prod---eu-dev)
- [Ejecucion](#ejecucion-operativa)
- [Estado aplicado (EU)](#estado-actual-resultado-real)
- [Checklist y riesgos](#checklist) / [Riesgos](#riesgos-y-consideraciones)
- [Siguiente paso](#siguiente-paso)

## Que cubre esta documentacion

| Pregunta | Donde se responde |
| --- | --- |
| Que recursos crea este stage? | [Alcance funcional](#alcance-funcional-de-este-stage), [modulo network](#modulo-modulesnetwork) |
| Que outputs exponen para otros stages? | [Arquitectura implementada](#arquitectura-implementada) (`outputs.tf`) |
| Como enlazar con 04 / 06 / 07? | [Siguiente paso](#siguiente-paso) |
| OBS vs credenciales Huawei del provider? | [Autenticacion](#autenticacion-backend-obs-vs-provider-huaweicloud) |

## Objetivo

Provisionar la red base para los dominios de la landing zone y exponer outputs reutilizables para CCE:

- `eu-prod` -> `10.30.0.0/16`
- `eu-dev` -> `10.31.0.0/16`
- `us-prod` -> `10.40.0.0/16` (pendiente de ejecucion en region US)

## Mapa unico de etapas (carpeta vs orden logico)

| Carpeta | Orden logico | Descripcion |
| --- | --- | --- |
| `stages/01-foundation` | 01 | Base Terraform, backend, estandares globales |
| `stages/02-rbac` | 02 | IAM/RBAC base |
| `stages/03-network` | 03 | Red base |
| `stages/04-dmz-subnets` | 04 | Subredes DMZ / borde / observabilidad |
| `stages/05-ecs-workloads` | 05 | ECS DMZ + ELB demo (opcional) |
| `stages/06-cce-subnets` | 06 | Subredes CCE (workers) |
| `stages/07-cce-clusters` | 07 | Clusters CCE |
| `stages/10-wireguard-dmz-vpn` | 10 | VPN WireGuard sobre ECS DMZ |

## Alcance funcional de este stage

Este stage crea la capa minima de red necesaria para avanzar a clusters:

- VPC por dominio (`eu-prod`, `eu-dev`, y luego `us-prod` por despliegue regional separado)
- Subred base por dominio
- Outputs con IDs para consumo en `stages/04-dmz-subnets`, `stages/06-cce-subnets` y `stages/07-cce-clusters`

No incluye todavia:

- NAT/EIP/SNAT de salida
- tablas de rutas avanzadas
- security groups base (pendiente)
- segmentacion public/private explicita

## Arquitectura implementada

### Stage `stages/03-network`

- `versions.tf`: Terraform + provider Huawei + backend `s3` compatible OBS.
- `backend.hcl`: key de state de red en OBS (`network/eu/prod/terraform.tfstate`).
- `providers.tf`: provider Huawei con AK/SK por variables.
- `variables.tf`: entradas del stage (region, dominios de red, credenciales).
- `locals.tf`: tags globales.
- `main.tf`: invoca `modules/network`.
- `outputs.tf`: expone `network_vpc_ids`, `network_subnet_ids`, `network_subnet_availability_zones`, `network_vpc_cidrs`, `network_subnet_cidrs` y `network_subnet_gateway_ips`.
- `terraform.tfvars`: valores de ejecucion (actualmente EU).

### Modulo `modules/network`

- `huaweicloud_vpc` por cada dominio de `network_domains`.
- `huaweicloud_vpc_subnet` por cada dominio.
- outputs:
  - `vpc_ids`
  - `subnet_ids`
  - `subnet_availability_zones`
  - `vpc_cidrs`
  - `subnet_cidrs`
  - `subnet_gateway_ips`
  - `network_domains`

### Peering y rutas entre VPCs (nuevo)

Este stage ahora soporta peering opcional entre dominios de `network_domains`:

- Variable: `vpc_peerings` (lista de pares requester/accepter).
- Recurso: `huaweicloud_vpc_peering_connection`.
- Rutas bidireccionales: `huaweicloud_vpc_route` (`type = "peering"`), una por cada sentido.
- Output: `network_vpc_peering_ids`.

Ficheros involucrados:

- `vpc_peering.tf`
- `variables.tf` (`vpc_peerings`)
- `locals.tf` (expansion de pares y rutas)
- `outputs.tf` (`network_vpc_peering_ids`)

## Variables y convenciones usadas

`network_domains` define los dominios de red:

- `cidr_block`: CIDR de la VPC
- `subnet_cidr`: CIDR de la subred base
- `gateway_ip`: gateway de la subred
- `availability_zone`: AZ explicita de la subred (por ejemplo `eu-west-101a`)

Convencion de tercer octeto dentro de cada VPC `/16` (para ampliar sin solapar la subred base):

- `10.x.1.0/24`: subred principal de este stage (workloads / CCE)
- `10.x.2.0/24`: DMZ (WireGuard, bastion)
- `10.x.3.0/24`: borde publico / ELB (WordPress)
- `10.x.4.0/24`: observabilidad privada (dashboard solo VPN)

Las filas `.2` a `.4` se crean en `stages/04-dmz-subnets`, no aqui.

Naming aplicado por modulo:

- VPC: `acme-<region>-<dominio>-vpc`
- Subnet: `acme-<region>-<dominio>-subnet-a`

## Dependencias

- Stage 01 (`stages/01-foundation`) completado.
- Stage 02 (`stages/02-rbac`) completado.
- Modulo `modules/network` disponible.

## Autenticacion (backend OBS vs provider Huawei)

Son **dos canales distintos**:

- **Backend `s3` (OBS)** suele usar en el entorno `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` (compatibilidad S3).
- **Provider `huaweicloud`** lee **`huaweicloud_access_key` / `huaweicloud_secret_key`** desde `terraform.tfvars` o desde **`TF_VAR_huaweicloud_access_key` / `TF_VAR_huaweicloud_secret_key`**.

Exportar solo `AWS_*` **no** rellena automaticamente el provider. Si usas el **mismo** par IAM para OBS y para la API Huawei, antes del `plan` podes hacer:

```bash
export TF_VAR_huaweicloud_access_key="$AWS_ACCESS_KEY_ID"
export TF_VAR_huaweicloud_secret_key="$AWS_SECRET_ACCESS_KEY"
```

(`TF_VAR_*` tiene prioridad sobre el valor del `.tfvars` para esas variables.)

Alternativa documentada solo en el provider (sin pasar por variables Terraform): `HW_ACCESS_KEY` / `HW_SECRET_KEY` omitiendo `access_key`/`secret_key` en el bloque provider; este repo **no** usa ese modo para evitar ambiguedades.

## Ejecucion operativa

1. Configurar credenciales del provider (tfvars locales o `TF_VAR_*` como arriba) y las del backend (`AWS_*` u otras que uses para OBS).
2. Inicializar backend:

   `terraform init -reconfigure -backend-config=backend.hcl`
3. Revisar plan:

   `terraform plan -var-file=terraform.tfvars`
4. Aplicar:

   `terraform apply -var-file=terraform.tfvars`
5. Verificar convergencia:

   `terraform plan -var-file=terraform.tfvars` -> `No changes`

## Peering entre VPCs (`eu-prod` <-> `eu-dev`)

Caso aplicado para habilitar acceso desde una ECS DMZ en prod al API privado CCE en dev:

```hcl
vpc_peerings = [
  {
    requester_domain = "eu-prod"
    accepter_domain  = "eu-dev"
  }
]
```

Comandos:

```bash
cd stages/03-network
terraform init -reconfigure -backend-config=backend.hcl
terraform plan  -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
terraform output network_vpc_peering_ids
```

Notas de troubleshooting real:

- Error `VPC.2800 route description contains invalid characters`: en rutas de Huawei usar descripciones simples ASCII (sin `>`/parentesis).
- Si el peering ya existe y fallan rutas, reintentar `apply`; Terraform crea solo las rutas pendientes.

## Estado actual (resultado real)

### Aplicado en EU-Dublin

Se aplico correctamente con `region = eu-west-101` y quedaron creados:

- VPC `eu-prod`: `<UUID_VPC_PROD>`
- VPC `eu-dev`: `<UUID_VPC_DEV>`
- Subnet `eu-prod`: `<UUID_SUBNET_PROD>` (AZ `eu-west-101a`)
- Subnet `eu-dev`: `<UUID_SUBNET_DEV>` (AZ `eu-west-101a`)

La **AZ** de cada subred se define ahora en `terraform.tfvars` (`network_domains.*.availability_zone`) y se expone en output:

`terraform output network_subnet_availability_zones`

(tras `init` + `plan`/`apply` en este stage, o leyendo el state en OBS).

State persistido correctamente en OBS (sin errores al finalizar apply).

Peering EU aplicado:

- `eu-prod` <-> `eu-dev` creado con rutas de ida y vuelta.
- Resultado operativo: conectividad TCP al API privado CCE dev (`<CCE_API_PRIVATE_IP>:5443`) desde ECS en VPC prod validada.

### Situacion de `us-prod`

`us-prod` esta definido conceptualmente, pero se comento en `terraform.tfvars` para evitar crear recursos US dentro de region EU.

Pendiente recomendado:

- ejecutar `us-prod` en region US con var-file/backends separados por region.

## Checklist

- [x] Crear VPC de `eu-prod`.
- [x] Crear VPC de `eu-dev`.
- [ ] Crear VPC de `us-prod` en region US.
- [x] Definir outputs de red para clusters CCE.
- [x] Validar plan convergente en EU despues del apply.

## Riesgos y consideraciones

- Si se mezcla `us-prod` en ejecucion EU, se crean recursos con nombre US en region EU.
- Credenciales en `terraform.tfvars` deben migrarse a variables de entorno y rotarse.
- Faltan componentes de red de salida/seguridad para workloads productivos (NAT/SG/rutas).

## Siguiente paso

1. Opcional pero recomendado para DMZ/WordPress/WG: `stages/04-dmz-subnets` (lee este state y anade subredes).
2. Opcional: `stages/05-ecs-workloads` para probar DMZ / ELB antes de CCE.
3. Subredes CCE: `stages/06-cce-subnets` (dev y prod, states separados; ver README del stage).
4. Clusters: `stages/07-cce-clusters` para EU (`eu-prod` y `eu-dev`) usando:

- `network_vpc_ids`
- `network_subnet_ids` (subred principal `10.x.1.0/24`)
- outputs del stage `06-cce-subnets` (`cce_subnet_ids_by_domain`, etc.) cuando el modulo CCE use subredes dedicadas

y planificar un flujo separado para `us-prod` cuando se habilite region US.
