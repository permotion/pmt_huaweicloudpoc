# Stage 04 - DMZ y subredes de borde

## Indice

- [Objetivo](#objetivo)
- [Recursos desplegados](#recursos-que-despliega-terraform)
- [Mapa de etapas](#mapa-de-etapas)
- [Convencion CIDR](#convencion-de-cidr-tercer-octeto)
- [Matriz WordPress / DMZ / NAT](#matriz-de-despliegue-recomendado-por-componente)
- [Integracion 05 / 06](#integracion-con-stage-05-ecs-workloads)
- [NAT opcional](#nat-y-salida-a-internet) (`nat_gateway.tf`)
- [Outputs](#outputs)
- [Checklist](#checklist)

## Que cubre esta documentacion

| Pregunta | Donde se responde |
| --- | --- |
| Que segmentos DMZ y que AZ usa el tfvars actual? | `terraform.tfvars`, [Objetivo](#objetivo), tabla [Convencion CIDR](#convencion-de-cidr-tercer-octeto) |
| NAT / EIP / SNAT / ruta default? | [NAT y salida](#nat-y-salida-a-internet), variables NAT |
| Como enlaza el stage 05 (ECS demo)? | [Integracion con stage 05](#integracion-con-stage-05-ecs-workloads) |
| Donde van las subredes **CCE**? | No en este stage; ver **`06-cce-subnets`** |

| Fichero | Contenido |
| --- | --- |
| `main.tf` | Modulo `dmz-subnets` (subredes extra). |
| `nat_gateway.tf` | NAT publico + EIP + SNAT + ruta `0.0.0.0/0` (si `enable_nat_gateway`). |
| `checks.tf` | Comprobaciones `check` para variables NAT. |
| `locals.tf` | VPC IDs, `extra_subnets_by_domain`, listas NAT. |
| `data.tf` | Remote state del stage 03-network. |

## Objetivo

Anadir subredes dentro de las VPC ya creadas en `stages/03-network`, sin modificar el state de Network, para segmentar:

- **dmz**: hosts con exposicion controlada (WireGuard, bastion).
- **public-edge**: borde hacia balanceadores publicos (WordPress detras de ELB).
- **private-obs**: observabilidad sin IP publica (dashboard accesible solo via VPN; SG restringe origenes al pool WireGuard).

Este stage solo crea **subredes** (y tags). NAT, rutas, ELB, ECS y security groups van en stages o modulos posteriores.

**Alcance por entorno (ejemplo en `terraform.tfvars`):** solo `**eu-prod`** recibe subredes extra (`dmz` + `public-edge`). `**eu-dev**` no suele aparecer aqui: la VPC dev tiene la subred principal del **03** y las subredes dedicadas a **nodos CCE** van en el stage **`06-cce-subnets`** (state separado dev/prod). Para DMZ/borde tambien en dev (WireGuard, ELB demo), agrega una clave `eu-dev` en `dmz_segments` con los segmentos que necesites.

Todas las subredes extra de **este** stage comparten la misma **`availability_zone`** global (variable `availability_zone`, por defecto `eu-west-101a`, alineada con la subred principal del 03 en EU).

## Recursos que despliega Terraform


| Tipo                          | Cantidad | Nombre / patron                     | Notas                                                                                                   |
| ----------------------------- | -------- | ----------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `data.terraform_remote_state` | 1        | `network`                           | Solo lectura del state de `03-network` (no crea recurso en la nube).                                    |
| `huaweicloud_vpc_subnet`      | **N**    | `acme-<region>-<dominio>-<segmento>` | Una por cada entrada en `dmz_segments` (ej. solo `eu-prod` con `dmz` + `public-edge` = **2** subredes). |


**N** = suma de `(subredes por dominio)` en `var.dmz_segments`. Cada subred se ancla a la **VPC** del dominio correspondiente (`network_vpc_ids` del remote state).

**No** crea: VPC, subred principal del 03, subredes **CCE** (eso es **`06-cce-subnets`**), IGW dedicado, ELB, ECS, security groups avanzados.

**Multi-AZ:** este modulo usa **una AZ** para todas las subredes DMZ/borde del `terraform.tfvars` actual. El multi-AZ de workers Kubernetes esta en **`06-cce-subnets`**.

## Mapa de etapas


| Carpeta                        | Orden | Descripcion                 |
| ------------------------------ | ----- | --------------------------- |
| `stages/01-foundation`         | 01    | Base Terraform, backend     |
| `stages/02-rbac`               | 02    | IAM/RBAC                    |
| `stages/03-network`            | 03    | VPC + subred principal      |
| `stages/04-dmz-subnets`        | 04    | Subredes extra (este stage) |
| `stages/05-ecs-workloads`      | 05    | ECS DMZ + ELB demo (opcional) |
| `stages/06-cce-subnets`        | 06    | Subredes CCE (workers)      |
| `stages/07-cce-clusters`       | 07    | Clusters CCE                 |
| `stages/10-wireguard-dmz-vpn`  | 10    | VPN WireGuard sobre ECS DMZ |


## Convencion de CIDR (tercer octeto)

Dentro de cada VPC `/16` de stage 03 (`10.30.0.0/16`, `10.31.0.0/16`, etc.):


| Tercer octeto | Rol           | Uso                                                                     |
| ------------- | ------------- | ----------------------------------------------------------------------- |
| `1`           | Principal     | Ya creada en 03-network (`subnet-a`); CCE / cargas internas por defecto |
| `2`           | `dmz`         | WireGuard, bastion                                                      |
| `3`           | `public-edge` | Subred para ELB / borde HTTP(S)                                         |
| `4`           | `private-obs` | Grafana / monitoreo; sin EIP; ingress desde rango de clientes WG        |
| `5`, `6`, ... | Reservado     | Convencion actual: **subredes CCE** (workers) en **`06-cce-subnets`** (ej. dev `10.31.5.0/24`, `10.31.6.0/24`). No las crea el 04. Coordinar para no solapar si anades mas segmentos DMZ. |


**WireGuard (pool de peers)**: debe ser un RFC1918 **ajeno** a estos CIDR de VPC (ej. `10.200.0.0/24`) para no solapar rutas. Se configura en el servidor WG, no en este stage.

Si necesitas mas segmentos **solo para DMZ/borde/obs**, continua la numeracion sin chocar con el inventario del **06** en esa VPC.

## Matriz de despliegue recomendado (por componente)

### Donde va WordPress (importante)

WordPress se divide en **dos piezas**; **no** va entero en `public-edge`:

1. **WordPress (servidor / ECS / VM con PHP, archivos, base local si aplica)**
  → subred **principal del stage 03** (`subnet-a`, CIDR `10.x.1.0/24`).  
   → **sin EIP publico** en el servidor: no recibe trafico directo desde Internet.
2. **Balanceador publico (ELB) que escucha 443/80**
  → subred `**public-edge`** (`10.x.3.0/24`).  
   → lleva la **EIP / listener publico**; Internet llega solo hasta el ELB.

Flujo: **Internet → ELB (`public-edge`) → WordPress (`10.x.1.0/24`)** (trafico privado dentro de la VPC hacia el puerto del target group).

Patron **no** recomendado salvo requisito muy claro: WordPress con **EIP propia** en `dmz` o en `public-edge` sin ELB (mas superficie de ataque y peor operacion).

---

Subredes de referencia por dominio: `**10.x.1.0/24`** = principal (stage 03), `**10.x.2`–`10.x.4**` = stage 04. La conectividad entre subredes la da la **VPC**; el aislamiento lo da el **security group** (y rutas/NAT cuando existan).


| Componente                                               | Subred recomendada                                                                 | Exposicion a Internet                     | Conexion tipica                                                               | SG / notas                                                                                        |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------- | ----------------------------------------- | ----------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| **ELB publico** (solo el balanceador frente a WordPress) | `public-edge`                                                                      | Si (EIP/listener publico del ELB)         | Internet → ELB → **WordPress en principal**                                   | Targets: ingress solo desde SG del ELB (o CIDR del LB segun modelo).                              |
| **WordPress (motor / ECS)** — PHP, `wp-content`, etc.    | **Solo** principal (`subnet-a` / `10.x.1.0/24`)                                    | No (sin EIP en el ECS)                    | Solo desde ELB en `public-edge` (no desde Internet directo)                   | ECS: 80/443 solo desde ELB; **no** abrir 80/443 a `0.0.0.0/0` en el ECS.                          |
| **WireGuard**                                            | `dmz`                                                                              | Si (UDP hacia **EIP** del ECS)            | Clientes → EIP:puerto WG; trafico hacia interior segun **AllowedIPs** + rutas | SG: UDP WG; SSH opcional solo desde IPs corporativas. Pool de peers **fuera** del CIDR de la VPC. |
| **Bastion / jump host**                                  | `dmz` (preferido) o principal                                                      | Opcional (EIP solo si hace falta)         | Admin → bastion → SSH a instancias internas                                   | SG: SSH desde IPs conocidas; salida controlada.                                                   |
| **Dashboard Grafana / UI de monitoreo**                  | `private-obs`                                                                      | No (sin EIP ni listener publico)          | Solo desde **VPN** (origen = pool WG o subred `dmz` segun diseno)             | SG: puerto UI solo desde CIDR clientes WG; sin ingress 0.0.0.0/0.                                 |
| **Prometheus / Alertmanager** (servidor, no UI publica)  | `private-obs` o principal                                                          | No                                        | Scrapes hacia targets en principal/CCE con SG acotado                         | Evitar exponer 9090 a Internet; restringir origenes.                                              |
| **CCE / node pools**                                     | Subredes **`06-cce-subnets`** (ej. `cce-101a` / `cce-101b`); control plane segun producto | No hacia Internet directo; egress con NAT si aplica                    | API Server Huawei; workloads en VPC                                              | No mezclar con `public-edge`; ver README del **06** y del **07**.                                  |
| **RDS / bases datos**                                    | Principal (hoy) o subred **data** futura                                           | No                                        | Solo desde SG de app, CCE, o bastion                                          | Nunca bind a 0.0.0.0/0; preferir subred data dedicada si crece el alcance.                        |
| **NAT Gateway** (cuando lo agreguen)                     | Suele ir en subred con ruta a Internet (`public-edge` o segmento **nat** dedicado) | Si (componente de borde)                  | Subredes privadas → ruta default via NAT                                      | Documentar tabla de rutas al implementarlo; no lo crea este stage.                                |


### Flujos resumidos (lectura rapida)

- **Web publica (WordPress):** Internet → **ELB en `public-edge`** → **ECS/VM WordPress en subred principal `10.x.1.0/24`**.
- **VPN:** Internet → **WireGuard (`dmz` + EIP)** → (tunel) → **dashboard (`private-obs`)** con SG al pool WG.
- **Plataforma interna:** **CCE / apps / RDS** en **principal**, sin borde publico directo.

## Dependencias

- `stages/03-network` aplicado y state en OBS accesible con el mismo `network_state_key` que uses aqui.

## Integracion

- `data.terraform_remote_state.network` lee `network_vpc_ids`.
- `var.dmz_segments` debe usar las **mismas claves** de dominio que `network_domains` en stage 03 (`eu-prod`, `eu-dev`, ...).

## Backend

- `backend.hcl`: key `dmz/eu/prod/terraform.tfstate` (ajustar por region/entorno si hace falta).

## Flujo

1. Completar credenciales en `terraform.tfvars` (o variables de entorno).
2. `terraform init -reconfigure -backend-config=backend.hcl`
3. `terraform plan -var-file=terraform.tfvars`
4. `terraform apply -var-file=terraform.tfvars`
5. (Opcional) Validar conectividad: `stages/05-ecs-workloads` con `network_domain` y `dmz_state_key` alineados a este stage (p. ej. `eu-prod`).

## Outputs

- `dmz_subnet_ids_by_domain`: mapa `dominio -> nombre_logico -> subnet_id` (solo incluye dominios presentes en `dmz_segments`, p. ej. hoy solo `eu-prod`).
- `dmz_subnet_cidrs_by_domain`: mismas claves con CIDR (util para documentar reglas SG)
- `dmz_availability_zone`: AZ configurada (variable `availability_zone` en `terraform.tfvars`).
- `dmz_subnet_availability_zones_by_domain`: mapa `dominio -> segmento -> AZ` (misma forma que `dmz_subnet_ids_by_domain`).
- `nat_gateway_ids_by_domain` / `nat_gateway_eip_addresses_by_domain`: si `enable_nat_gateway`, IDs y EIPs de salida por dominio; si no, mapas vacios.

## Ejemplos de uso de outputs (shell)

Desde `stages/04-dmz-subnets` tras un `apply`. Terraform envuelve cada output en `.value` al volcar todo el JSON:

Listar segmentos de un dominio:

```bash
cd stages/04-dmz-subnets
terraform output -json | jq '.dmz_subnet_ids_by_domain.value["eu-prod"] | keys'
```

**subnet_id** de `public-edge` en `eu-prod`:

```bash
terraform output -json | jq -r '.dmz_subnet_ids_by_domain.value["eu-prod"]["public-edge"]'
```

CIDR por segmento (misma forma que IDs):

```bash
terraform output -json | jq '.dmz_subnet_cidrs_by_domain.value["eu-prod"]'
```

Si usas `terraform output -json nombre_output` (un solo output), la forma del JSON puede variar segun version de Terraform; el patron `terraform output -json | jq '.NOMBRE.value'` es el mas estable.

## Integracion con stage 05 (ECS workloads)

El stage `stages/05-ecs-workloads` consume este state mediante:

- `dmz_state_key` en el **05** → debe coincidir con la **key** del `backend.hcl` del 04 (ej. `dmz/eu/prod/terraform.tfstate`).
- `network_domain` → misma cadena que una clave de `dmz_segments` aqui (ej. `eu-prod`).

El 05 lee `dmz_subnet_ids_by_domain[network_domain][var.dmz_host_subnet_segment]`, `elb_subnet_segment`, `elb_ecs_backend_subnet_segment`, etc. Si cambias nombres de segmentos en el 04, actualiza las variables homonimas en el 05.

### NAT y salida a Internet

Por defecto el stage **solo** crea subredes. Opcionalmente puedes activar **NAT Gateway publico** en este mismo stage (fichero `nat_gateway.tf`).

#### Comportamiento con `enable_nat_gateway = true`

Por cada dominio afectado (ver variables abajo) se crea:

1. **EIP** dedicada al SNAT (cargo por trafico segun `charge_mode`).
2. **NAT Gateway** en el segmento `nat_gateway_subnet_segment` (por defecto `public-edge`; debe existir en `dmz_segments`).
3. **Reglas SNAT**: una por **cada subred extra** definida en `dmz_segments` para ese dominio (comparten la misma EIP).
4. **Ruta en la tabla de rutas por defecto de la VPC**: `0.0.0.0/0` → NAT.

Eso da **salida a Internet** a:

- Todas las subredes **extra** del stage 04 en esa VPC.
- La **subred principal** del stage 03 en la misma VPC (misma tabla de rutas por defecto), salvo que ya tuvierais otra ruta `0.0.0.0/0` (en ese caso el `apply` fallara: hay que resolver conflicto a mano).

Las ECS con **EIP propia** (p. ej. DMZ del 05) siguen pudiendo usar esa EIP; el NAT cubre el trafico sin EIP o sin ruta previa.

#### Variables NAT (stage 04)

| Variable | Default | Descripcion |
| --- | --- | --- |
| `enable_nat_gateway` | `false` | Activa todo el bloque NAT + SNAT + ruta. |
| `nat_gateway_domains` | `null` | Lista de dominios (`dmz_segments`); `null` = todos los dominios definidos en `dmz_segments`. |
| `nat_gateway_subnet_segment` | `public-edge` | Donde se ancla el NAT (debe existir en `dmz_segments`). |
| `nat_gateway_spec` | `1` | Tamano del NAT en Huawei (`1`..`4`). |
| `nat_gateway_eip_bandwidth_mbps` | `5` | Ancho de banda de la EIP. |
| `nat_gateway_eip_publicip_type` | `5_bgp` | Tipo de IP publica. |

#### Outputs NAT

- `nat_gateway_ids_by_domain`
- `nat_gateway_eip_addresses_by_domain` (IP de salida compartida por SNAT en ese dominio)

#### Ejemplo en `terraform.tfvars`

```hcl
enable_nat_gateway = true
# nat_gateway_domains = ["eu-prod"]   # opcional; por defecto todos los dominios de dmz_segments
```

#### Riesgos y comprobaciones

- **Coste:** NAT + EIP de trafico.
- **Plan previo:** revisar si ya existe ruta `0.0.0.0/0` en la VPC.
- **Prueba desde una ECS privada:** `curl -sI https://archive.ubuntu.com` (debe devolver cabeceras HTTP).

El demo del stage 05 puede seguir usando **Python** sin `apt`; con NAT activado ya podrias instalar **nginx** por `cloud-init` si lo cambias.

### Ruta `0.0.0.0/0` hacia NAT (Terraform)

- En **`huaweicloud_vpc_route`** el tipo valido para siguiente salto NAT Gateway en Huawei es **`type = "nat"`** (no `nat_gateway`).
- Si la VPC ya tenia una ruta por defecto no gestionada por Terraform, el apply puede fallar con **VPC.2812** (*destination already exists*): hay que **importar** la ruta existente o alinear la tabla fuera de Terraform.

## Integracion con stage 06 (subredes CCE)

- El **04** no crea subredes para nodos Kubernetes. Esas subredes viven en **`stages/06-cce-subnets`** (modulo `cce-subnets`), con **states OBS separados** para EU dev y EU prod.
- El NAT/SNAT del **04** aplica a las subredes definidas en **`dmz_segments`** del dominio (p. ej. `eu-prod`). Las subredes del **06** en la **misma VPC** comparten la **misma tabla de rutas por defecto**, asi que si activais NAT en **eu-prod**, los nodos en subredes CCE de esa VPC tambien pueden usar esa salida (salvo rutas mas especificas).

## Checklist

- Ajustar `dmz_segments` si tu plan de IP difiere del ejemplo.
- `plan`/`apply` en EU.
- Rotar AK/SK si estuvieron en git (usar env vars en CI).

