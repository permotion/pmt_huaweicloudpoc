# Stage 06 — Subredes CCE (workers Kubernetes)

## Indice

- [Objetivo](#objetivo)
- [Por que separado del 04](#por-que-un-stage-aparte-del-04)
- [Contenido del directorio](#contenido-del-directorio)
- [Modulo `cce-subnets`](#modulo-modulescce-subnets)
- [Variables](#variables-del-stage-resumen)
- [EU dev / EU prod](#eu-dev--estado-actual-documentado-ejemplo-real)
- [Dependencias y ejecucion](#dependencias)
- [NAT y salida](#nat-y-salida-a-internet-nodos-privados)
- [Hecho](#hecho-repo--entorno-eu-dev-cuando-aplica) · [Pendiente](#pendiente-evolucion-y-huecos)
- [Contrato para el stage 07](#contrato-de-salida-para-el-stage-07)
- [Troubleshooting](#problemas-conocidos-troubleshooting)
- [Mapa de etapas](#mapa-de-etapas-referencia)

## Objetivo

Crear red dedicada para CCE en un unico stage: **subredes workers** + **egress opcional con NAT** (EIP, NAT Gateway, SNAT y ruta `0.0.0.0/0`) por dominio. Se separa de **04** (DMZ/borde) para que `07-cce-clusters` pueda depender solo de `06`.

## Por que un stage aparte del 04

| Criterio | 04-dmz-subnets | 06-cce-subnets (este) |
| --- | --- | --- |
| Rol | DMZ, ELB/VIP, NAT de borde | Networking de **workers CCE** + NAT opcional de egress CCE |
| Convencion CIDR | `.2` dmz, `.3` public-edge, `.4` obs | `.5+` por convencion acordada (ej. `.5`/`.6` dev) |
| State Terraform | Un state (ej. `dmz/eu/prod/terraform.tfstate`) | **States separados** EU dev vs EU prod (menor blast radius) |
| Tag en subred | Tags del stage 04 | Tag **`role=cce-nodes`** (module `cce-subnets`) |

## Contenido del directorio

| Archivo | Rol |
| --- | --- |
| `versions.tf` | `required_version`, backend `s3`, provider `huaweicloud/huaweicloud`. |
| `providers.tf` | Credenciales y region. |
| `backend-eu-dev.hcl` | Key OBS: `cce-subnets/eu/dev/terraform.tfstate`. |
| `backend-eu-prod.hcl` | Key OBS: `cce-subnets/eu/prod/terraform.tfstate`. |
| `data.tf` | `terraform_remote_state` → **network** (03). |
| `locals.tf` | Tags `stage=06-cce-subnets`, `network_vpc_ids`, ensamblado `cce_subnets_by_domain`. |
| `main.tf` | Modulo `../../modules/cce-subnets`. |
| `variables.tf` | `cce_segments`, NAT opcional (`enable_cce_nat_gateway`, etc.), credenciales, remote state. |
| `nat_gateway.tf` | NAT CCE: EIP + NAT Gateway + SNAT por segmento + ruta default. |
| `outputs.tf` | IDs/CIDRs/AZ de subred + contrato NAT (`cce_nat_gateway_ids_by_domain`, etc.). |
| `checks.tf` | Validaciones de dominios y segmento NAT ancla. |
| `eu-dev.tfvars` | Ejemplo **EU dev** aplicado: `eu-dev` + `10.31.5.0/24` / `10.31.6.0/24`. |
| `eu-prod.tfvars` | Plantilla **EU prod** (`cce_segments` vacio hasta definir; ejemplo comentado). |

## Modulo `modules/cce-subnets`

- Declara **`required_providers`** con `source = "huaweicloud/huaweicloud"` (obligatorio: sin `versions.tf` en el modulo, `terraform init` puede intentar `hashicorp/huaweicloud` y fallar).
- Variables: `cce_subnets_by_domain` (misma forma que el antiguo mapa de subredes del `dmz-subnets` pero semantica CCE), `default_availability_zone` para segmentos que no fijen AZ.
- Recurso: `huaweicloud_vpc_subnet.cce` con nombre `acme-<region>-<dominio>-<segmento>`.

## Variables del stage (resumen)

| Variable | Descripcion |
| --- | --- |
| `cce_segments` | Mapa `dominio -> segmento -> { cidr, gateway_ip, optional availability_zone }`. Debe usar **las mismas claves** que `network_domains` en el 03 (`eu-dev`, `eu-prod`, ...). |
| `default_availability_zone` | AZ por defecto si un segmento no define `availability_zone` (p. ej. `eu-west-101a`). |
| `network_state_key` | Clave del objecto OBS del state de **03-network** (mismo bucket que el resto de stages). |
| `enable_cce_nat_gateway` | Activa NAT para dominios CCE definidos. |
| `cce_manage_default_route` | Si crear ruta `0.0.0.0/0` hacia ese NAT (`true` por defecto; `false` si ya existe ruta default). |
| `cce_nat_gateway_domains` | Dominios con NAT (null = todos los de `cce_segments`). |
| `cce_nat_gateway_subnet_segment` | Segmento donde se ancla el NAT (p. ej. `cce-101a`). |
| `remote_state_*` | Bucket, endpoint, region placeholder para backend S3-compatible OBS. |

## EU dev — estado actual documentado (ejemplo real)

Tras un apply exitoso con `eu-dev.tfvars` se obtienen **dos subredes** en la VPC `eu-dev` (`10.31.0.0/16`):

| Segmento   | CIDR            | AZ              | Uso previsto        |
| ---------- | --------------- | --------------- | ------------------- |
| `cce-101a` | `10.31.5.0/24`  | `eu-west-101a`  | Node pool CCE (AZ a) |
| `cce-101b` | `10.31.6.0/24`  | `eu-west-101b`  | Node pool CCE (AZ b) |

Outputs Terraform (nombres exactos):

- `cce_subnet_ids_by_domain["eu-dev"]["cce-101a"]`, `cce_subnet_ids_by_domain["eu-dev"]["cce-101b"]`
- `cce_subnet_cidrs_by_domain` y `cce_subnet_availability_zones_by_domain` (misma estructura anidada)

**IDs de ejemplo** (sustituir por los vuestros tras cada apply): dependen de la region/cuenta; consultar `terraform output` como fuente de verdad.

## EU prod (pendiente de definir)

- Editar `eu-prod.tfvars` y rellenar `cce_segments.eu-prod` (en el repo hay un **bloque comentado** con `10.30.5.0/24` y `10.30.6.0/24` como **opcion A**: par multi-AZ compartido).
- **Opcion B** (aislamiento por namespace / tenant): varias parejas de subredes (p. ej. `10.30.5`–`10.30.10`) — documentado en diseno de plataforma; no duplicar CIDR con **04** (`.2`–`.3` ya usados por dmz/public-edge en prod).
- Inicializar backend **prod** solo cuando toque: `init -reconfigure -backend-config=backend-eu-prod.hcl`.

## Dependencias

1. **`stages/03-network`** aplicado: deben existir `network_vpc_ids` para cada clave usada en `cce_segments`.
2. CIDRs **contenidos** en la VPC del 03 y **sin solaparse** con subred principal (`.1`), DMZ/borde del 04 (`.2`, `.3`, ...), ni otras subredes ya creadas a mano.

## Ejecucion — EU dev

```bash
cd stages/06-cce-subnets
terraform init -reconfigure -backend-config=backend-eu-dev.hcl
terraform plan  -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars
terraform output
```

## Ejecucion — EU prod

```bash
cd stages/06-cce-subnets
# 1. Completar cce_segments en eu-prod.tfvars
terraform init -reconfigure -backend-config=backend-eu-prod.hcl
terraform plan  -var-file=eu-prod.tfvars
terraform apply -var-file=eu-prod.tfvars
```

## Migracion desde un intento anterior en 04

Si en algun momento los segmentos CCE de **eu-dev** estuvieron en `dmz_segments` del **04** y ya estan en estado Terraform:

- Quitar esos segmentos del 04 y hacer **plan** puede proponer **destroy** de las subredes antiguas.
- Opciones: **`terraform state mv`** desde el modulo del 04 al modulo del 06 (avanzado), **import** de subredes existentes en el nuevo root, o ventana de **destroy + create** (corte breve).

Si **nunca** aplicasteis CCE en el 04, no aplica.

## NAT y salida a Internet (nodos privados)

Este stage **puede** crear NAT dedicado de CCE:

- `huaweicloud_vpc_eip.cce_nat`
- `huaweicloud_nat_gateway.cce`
- `huaweicloud_nat_snat_rule.cce_subnet` (una por cada segmento CCE del dominio)
- `huaweicloud_vpc_route.internet_via_cce_nat` (`destination = 0.0.0.0/0`, `type = "nat"`)

En `eu-dev.tfvars` queda activado (`enable_cce_nat_gateway = true`) para arrancar CCE sin depender de NAT del stage 04.

### Ruta default `0.0.0.0/0` y `cce_manage_default_route`

Si la VPC ya tenia una ruta default hacia otro NAT (**error API `VPC.2812` — ruta duplicada**), se puede fijar `cce_manage_default_route = false` para que Terraform **no** cree `huaweicloud_vpc_route.internet_via_cce_nat`. En ese caso la salida a Internet de los nodos en subredes CCE depende de que la **ruta existente** apunte al NAT correcto; hay que **comprobar en consola** (tabla de rutas asociada a las subredes CCE) que el siguiente salto sea el **NAT CCE** de este stage, no un NAT antiguo del **04** u otra puerta.

El tipo de recurso en Huawei Cloud debe ser `type = "nat"` en la ruta (no `nat_gateway`).

## Hecho (repo + entorno EU dev cuando aplica)

### En codigo (ya mergeado)

- Modulo `modules/cce-subnets` con `versions.tf` y proveedor `huaweicloud/huaweicloud` (evita `init` contra `hashicorp/huaweicloud`).
- Root `06-cce-subnets`: `data.terraform_remote_state` hacia **03-network**, `cce_segments`, modulo de subredes, `checks.tf`, `outputs.tf` con contrato NAT y listas de subnets por dominio.
- `nat_gateway.tf`: EIP, NAT Gateway, reglas SNAT por segmento CCE del dominio, ruta default opcional hacia ese NAT.
- **Backends OBS separados**: `backend-eu-dev.hcl` y `backend-eu-prod.hcl` (keys distintas, menor blast radius).
- Variables documentadas: `enable_cce_nat_gateway`, `cce_nat_gateway_*`, `cce_manage_default_route`.

### En entorno (referencia; la cuenta es la fuente de verdad)

Tras `apply` con `eu-dev.tfvars` deberia haber, como minimo:

- Dos subredes CCE (`cce-101a`, `cce-101b`) en la VPC `eu-dev`, con AZ distintas segun tfvars.
- Si NAT esta activo: NAT dedicado CCE, SNAT, EIP publica; outputs `cce_nat_gateway_*`, `cce_egress_enabled_by_domain`.
- Lista estable `cce_nodepool_subnet_ids_by_domain["eu-dev"]` para encajar node pools multi-AZ en el **07** cuando se cablee el remote state.

Comprobar siempre con `terraform output` en vuestra cuenta.

## Pendiente (evolucion y huecos)

| Area | Detalle |
| --- | --- |
| **EU prod** | Rellenar `eu-prod.tfvars`: `cce_segments`, NAT (`enable_cce_nat_gateway`, dominios, segmento ancla), y decision sobre `cce_manage_default_route` vs **import** de ruta existente. |
| **Ruta default no gestionada por TF** | Si `cce_manage_default_route = false`, revision operativa de que el next-hop NAT sea el deseado tras cambios manuales en la VPC. |
| **Integracion con 07** | El stage **07** ya consume el state del **06** y crea node pools por segmento CCE (multi-AZ en `eu-dev`). |
| **Seguridad** | No versionar AK/SK en tfvars; rotar claves si alguna vez se commitearon. |

## Contrato de salida para el stage 07

Outputs pensados para que el cluster y los node pools lean **subred y AZ** desde este stage, sin depender de la subred “principal” del 03:

| Output | Contenido | Uso previsto en 07 |
| --- | --- | --- |
| `cce_subnet_ids_by_domain` | Mapa `dominio -> segmento -> subnet_id` | Un pool por segmento o seleccion explicita por AZ |
| `cce_nodepool_subnet_ids_by_domain` | Lista **ordenada** de IDs por dominio | Bucle sobre pools multi-AZ alineado al orden de segmentos en tfvars |
| `cce_subnet_availability_zones_by_domain` | AZ por segmento | Parametro `availability_zone` del `node_pool` / equivalente |
| `cce_subnet_cidrs_by_domain` | CIDR por segmento | Documentacion, reglas de red, troubleshooting |
| `cce_nat_gateway_ids_by_domain` / `cce_nat_gateway_eip_addresses_by_domain` | NAT y IP publica de egress | Runbooks, allowlists salientes |
| `cce_egress_enabled_by_domain` | Si el dominio entra en el reparto NAT de este stage | Comprobar coherencia antes de asumir SNAT |

**Estado real hoy:** el **07** ya lee `terraform_remote_state` de **03** y **06**. Para cada dominio, toma la primera subred CCE para `cluster_subnet_id` y crea **node pools por cada segmento CCE** del 06 (si no hay segmentos en el dominio, cae al fallback de subred principal del 03).

## Problemas conocidos (troubleshooting)

| Error | Causa | Accion |
| --- | --- | --- |
| `registry.terraform.io/hashicorp/huaweicloud` | Modulo sin `required_providers` | Asegurar `modules/cce-subnets/versions.tf` con `huaweicloud/huaweicloud`. |
| `VPC.2812` / ruta duplicada | La VPC ya tiene `0.0.0.0/0` en la tabla por defecto | Pon `cce_manage_default_route = false`, o **import**: `terraform import 'huaweicloud_vpc_route.internet_via_cce_nat["<dominio>"]' '<route_table_id>/0.0.0.0/0'` (ID de tabla suele aparecer en el error API). Verifica que el siguiente salto apunte al NAT CCE. |
| Plan destruye subredes al mover de 04 a 06 | Mismo CIDR en dos roots | Migracion de state o import; ver arriba. |

## Seguridad

- No commitear AK/SK en `*.tfvars`; usar `TF_VAR_huaweicloud_*` en CI o ficheros ignorados por git.

## Mapa de etapas (referencia)

| Orden | Carpeta |
| --- | --- |
| 03 | `03-network` |
| 04 | `04-dmz-subnets` |
| 05 | `05-ecs-workloads` (opcional) |
| **06** | **`06-cce-subnets` (este)** |
| 07 | `07-cce-clusters` |
| 08 | `08-ingress-platform` |
| 09 | `09-apigateway-edge` |
| 10 | `10-wireguard-dmz-vpn` |
