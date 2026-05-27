# Stage 05 — ECS workloads (DMZ + ELB demo)

## Indice

- [Contenido del directorio](#contenido-del-directorio)
- [Dependencias y orden](#dependencias-y-orden)
- [Backend y state](#backend-y-state)
- [Variables principales](#variables-principales-resumen)
- [Arquitectura de trafico](#arquitectura-flujo-de-trafico)
- [Cloud-init y NAT](#cloud-init-y-demo-http)
- [SSH](#ssh-huawei--openssh)
- [ELB troubleshooting](#elb-problemas-tipicos)
- [Seguridad](#seguridad)

Terraform **root** único con **state unificado** en OBS (S3-compatible). Despliega hasta **dos cargas** opcionales sobre las subredes del **stage 04** y la VPC del **stage 03**.

## Documentacion incluida en este README

| Tema | Cobertura |
| --- | --- |
| Dependencias con **03** y **04** | [Dependencias y orden](#dependencias-y-orden); `dmz_state_key` vs state del 04 |
| Relacion con **06 CCE** | Opcional; este demo **no** lee el state del 06 (solo 03+04) |
| Activar/desactivar modulos | Tabla [Activacion de modulos](#activacion-de-modulos) |
| Problemas ELB 502 / health | [ELB: problemas tipicos](#elb-problemas-tipicos) |

## Contenido del directorio

| Archivo | Rol |
| --- | --- |
| `versions.tf` | `required_version`, provider `huaweicloud`. |
| `providers.tf` | Credenciales y región. |
| `backend.hcl` | Bucket, key y endpoint OBS del **state de este stage**. |
| `data.tf` | `terraform_remote_state` → **network** (03) y **dmz** (04). |
| `locals.tf` | Tags, CIDR VPC, IDs de subred, **cloud-init** DMZ y ELB. |
| `variables.tf` | Variables del stage (ver tabla abajo). |
| `dmz_multiport.tf` | Módulo `ecs-dmz-multiport`: ECS borde con **22/80/UDP 51820** y EIP opcional. |
| `elb_web.tf` | Módulo `ecs-http-behind-elb`: **ELB** + ECS backend HTTP de demo. |
| `outputs.tf` | URLs, IPs, IDs para pruebas y enlaces con otros stages. |

## Dependencias y orden

1. **`stages/03-network`** aplicado (`network_state_key` alineado).
2. **`stages/04-dmz-subnets`** aplicado (`dmz_state_key` alineado).
3. Este stage (`05-ecs-workloads`).

`network_domain` debe existir en **ambos** remote states (misma clave que en 03/04, p. ej. `eu-prod`).

Este stage **no** consume el state de **`06-cce-subnets`**: el demo ECS/ELB solo necesita **03** + **04**. El orden tipico de landing zone es:

`01` -> `02` -> `03` -> `04` -> (**opcional** `05`) -> `06-cce-subnets` -> `07-cce-clusters` -> `08-ingress-platform` -> `09-apigateway-edge` -> `10-wireguard-dmz-vpn`.

## Backend y state

`backend.hcl` define por defecto:

- **Bucket:** `<YOUR_OBS_BUCKET>` (ajustar si usáis otro).
- **Key:** `ecs/workloads/eu/terraform.tfstate` (un solo state para DMZ + ELB).
- **Endpoint OBS:** región Huawei (ej. `https://obs.eu-west-101.myhuaweicloud.eu`).

Inicialización típica:

```bash
cd stages/05-ecs-workloads
terraform init -reconfigure -backend-config=backend.hcl
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

## Activación de módulos

| Variable | Default | Efecto |
| --- | --- | --- |
| `enable_dmz_multiport` | `true` | Crea `module.dmz_host[0]` (ECS DMZ). |
| `enable_elb_web` | `true` | Crea `module.web_demo[0]` (ELB + ECS backend). |

Al menos una debe ser `true` (bloque `check "at_least_one_workload"`).

## Subredes (stage 04)

Los segmentos por defecto vienen de variables enlazadas a outputs de **04**:

| Variable | Default | Uso |
| --- | --- | --- |
| `dmz_host_subnet_segment` | `dmz` | NIC de la ECS DMZ. |
| `elb_subnet_segment` | `public-edge` | VIP del balanceador. |
| `elb_ecs_backend_subnet_segment` | `public-edge` | NIC de la ECS detrás del ELB. |

Podéis separar ELB y backend en subredes distintas (p. ej. VIP en `public-edge` y ECS en la principal del 03) cambiando solo estas variables, si el diseño de red lo permite.

## Variables principales (resumen)

| Variable | Descripción breve |
| --- | --- |
| `region`, `org`, `owner`, `cost_center` | Metadatos / tags. |
| `huaweicloud_access_key`, `huaweicloud_secret_key` | Credenciales (preferible **no** commitear; usar env `TF_VAR_` en CI). |
| `remote_state_bucket`, `remote_state_endpoint`, `remote_state_region` | Acceso al bucket de states. |
| `network_state_key` | Key del state **03-network**. |
| `dmz_state_key` | Key del state **04-dmz-subnets**. |
| `network_domain` | Dominio lógico (ej. `eu-prod`) presente en 03 y 04. |
| `ecs_key_pair` | Nombre del **key pair** en Huawei (p. ej. `ecs-pro-keypair-rsa2048`). |
| `ecs_image_name` | Nombre exacto de imagen pública (ej. `Ubuntu 22.04 server 64bit`). |
| `ecs_flavor_id` | Opcional; vacío = flavor mínimo en la AZ. |
| `dmz_allow_access_cidr` | Origen permitido a **22, 80, UDP 51820** en la DMZ (restringir en prod). |
| `dmz_associate_public_eip` | EIP pública en la DMZ (apt/updates/SSH desde Internet). |
| `dmz_open_wireguard_tcp_51820` | Regla extra TCP 51820 si hace falta. |

## Outputs y uso rápido

| Output | Cuándo es no-null |
| --- | --- |
| `dmz_host_public_ip`, `dmz_host_private_ip`, `dmz_host_instance_id`, `dmz_host_security_group_id` | `enable_dmz_multiport` y módulo activo. |
| `dmz_host_public_url` | Además, `dmz_associate_public_eip = true`. |
| `elb_public_ip`, `public_http_url`, `elb_backend_private_ip`, `elb_backend_instance_id` | `enable_elb_web`. |

Ejemplos:

```bash
terraform output -raw public_http_url
terraform output -raw dmz_host_public_ip
terraform output -json | jq 'keys'
```

## Arquitectura (flujo de tráfico)

```mermaid
flowchart LR
  subgraph internet [Internet]
    U[Usuario]
  end
  subgraph dmz [Subred dmz]
    DMZ[ECS DMZ nginx + SSH + WG]
    EIP1[EIP DMZ]
  end
  subgraph edge [Subred public-edge]
    ELB[ELB + EIP]
    BE[ECS backend demo HTTP]
  end
  U -->|80| ELB
  U -->|22/80| EIP1
  EIP1 --> DMZ
  ELB -->|privado| BE
```

- **DMZ:** tráfico directo a la **EIP** de la ECS (HTTP de prueba, SSH, WireGuard según SG).
- **ELB:** tráfico a la **EIP del ELB**; el balanceador habla con el backend por red **privada** en la VPC.

## Cloud-init y demo HTTP

### DMZ (`locals.cloud_init_dmz`)

- `#cloud-config` con **nginx** vía `packages` (la ECS tiene **EIP** → suele poder hacer `apt`).
- Página de prueba en `/var/www/html/...`.

### Backend detrás del ELB (`locals.cloud_init_elb`)

- **Script bash** (`#!/bin/bash`) que instala unidad **systemd** `elb-demo-http.service`.
- Sirve contenido estático con **`python3 -m http.server 80`** sobre `/opt/elb-demo`.
- **Motivo:** en subred **sin NAT** hacia Internet, `apt install nginx` suele **fallar**; el ELB quedaba en **502** sin proceso en el puerto 80. Python viene en la imagen Ubuntu Server típica de Huawei.

Si activáis **NAT** en el [stage 04](../04-dmz-subnets/README.md) (`enable_nat_gateway = true`), las ECS privadas tendrán salida a Internet y podréis volver a **nginx** por `apt` en el `user_data` del backend si lo cambiáis.

## SSH (Huawei + OpenSSH)

### Usuario

En imágenes Ubuntu de catálogo Huawei, el login SSH suele ser **`root`**, no `ubuntu`.

### Clave

La clave privada debe coincidir con el **key pair** configurado en `ecs_key_pair` (y subido en la consola Huawei).

### DMZ (acceso directo)

```bash
KEY=/ruta/ecs-pro-keypair-rsa2048.pem
DMZ=$(terraform output -raw dmz_host_public_ip)
chmod 600 "$KEY"
ssh -i "$KEY" -o StrictHostKeyChecking=accept-new "root@${DMZ}" 'uname -a'
```

### Backend (solo IP privada) vía DMZ como bastión

OpenSSH a veces **no aplica `-i` al salto** con `-J`. Usad **ProxyCommand** repitiendo la clave en el SSH interno:

```bash
KEY=/ruta/ecs-pro-keypair-rsa2048.pem
DMZ=$(terraform output -raw dmz_host_public_ip)
BACK=$(terraform output -raw elb_backend_private_ip)

ssh -i "$KEY" -o StrictHostKeyChecking=accept-new \
  -o "ProxyCommand=ssh -i $KEY -W %h:%p -o StrictHostKeyChecking=accept-new root@${DMZ}" \
  "root@${BACK}" 'systemctl status elb-demo-http --no-pager; curl -sS -o /dev/null -w "%{http_code}\n" http://127.0.0.1/'
```

El módulo ELB incluye **ingress TCP 22 desde `vpc_cidr`** en el SG del backend para permitir este salto desde la DMZ (además de **100.125.0.0/16** para operaciones KPS de key pair).

## Key pair en las ECS

- Terraform lleva **`lifecycle { ignore_changes = [key_pair] }`** en las instancias: **no** se intenta el reemplazo in-place vía API Huawei (suele fallar con `FAILED_REPLACE` o exigir PEM / condiciones de red).
- Para **rotar** el key pair de una VM ya creada: cambiad `ecs_key_pair` en `terraform.tfvars` y aplicad **recreación** de la instancia:

```bash
terraform apply -var-file=terraform.tfvars \
  -replace='module.dmz_host[0].huaweicloud_compute_instance.this'

terraform apply -var-file=terraform.tfvars \
  -replace='module.web_demo[0].huaweicloud_compute_instance.backend'
```

Tras recrear el backend, comprobad que el **miembro del pool** sigue sano y que `public_http_url` responde **200**.

## ELB: problemas típicos

| Síntoma | Causa habitual | Qué revisar |
| --- | --- | --- |
| **502** | Nada escucha en **:80** en el backend, o miembro **unhealthy**. | `curl` a `public_http_url`; SSH al backend y `ss -lntp \| grep :80`; consola ELB → pool → salud del miembro. |
| **502** tras cambios de pool/listener | Drift en Huawei (pool con `listener_id`, listener sin `default_pool_id`). | El módulo usa recursos renombrados (`backend_http`, `port_80`) para forzar recreación limpia si hiciera falta; ver historial en Git. |
| Plan no toca ELB | Provider no muestra diff. | `terraform state show` del listener/pool; si hace falta, `-replace` selectivo. |

Health check del pool: **HTTP** a `/` (debe responder **200** el servicio demo).

## Pruebas de validación (checklist)

Desde este directorio, con `KEY` apuntando a la clave RSA correcta:

```bash
terraform output
ELB_URL=$(terraform output -raw public_http_url)
DMZ_URL=$(terraform output -raw dmz_host_public_url)

# TCP
nc -vz "$(terraform output -raw elb_public_ip)" 80
nc -vz "$(terraform output -raw dmz_host_public_ip)" 22
nc -vz "$(terraform output -raw dmz_host_public_ip)" 80

# HTTP
curl -sSI --max-time 15 "$ELB_URL"      # esperado: 200
curl -sSI --max-time 15 "$DMZ_URL"      # esperado: 200

# SSH DMZ
ssh -i "$KEY" -o StrictHostKeyChecking=accept-new \
  "root@$(terraform output -raw dmz_host_public_ip)" 'echo ok'
```

## Migración desde layouts antiguos

Antes podían existir states separados (`ecs/dmz-multiport/...`, `ecs/elb-web-demo/...`). Este stage usa **una sola key** (ver `backend.hcl`). Si teníais recursos viejos: `terraform destroy` en los roots antiguos o `terraform state mv` / import hacia este state, con cuidado de no duplicar recursos en la nube.

## Documentacion relacionada

- [Stage 04 — DMZ y subredes](../04-dmz-subnets/README.md) (segmentos, CIDR, NAT y enlace con este stage).
- [Stage 06 — Subredes CCE](../06-cce-subnets/README.md) (workers Kubernetes; independiente de este demo ECS).
- [README raiz del repo](../../README.md) (orden de stages).

## Seguridad

- **No** commitear `terraform.tfvars` con AK/SK ni claves privadas `.pem`.
- En CI, usar variables de entorno `TF_VAR_huaweicloud_access_key`, etc.
- Restringir `dmz_allow_access_cidr` fuera de laboratorios.

## Referencias de módulos

- `modules/ecs-dmz-multiport`
- `modules/ecs-http-behind-elb`

## Ejemplo mínimo de `terraform.tfvars` (sin secretos)

```hcl
org         = "acme"
region      = "eu-west-101"
owner       = "platform-team"
cost_center = "cc-0000"

remote_state_bucket   = "<YOUR_OBS_BUCKET>"
remote_state_endpoint = "https://obs.eu-west-101.myhuaweicloud.eu"
network_state_key     = "network/eu/prod/terraform.tfstate"

network_domain = "eu-prod"
dmz_state_key    = "dmz/eu/prod/terraform.tfstate"

ecs_key_pair   = "ecs-pro-keypair-rsa2048"
ecs_image_name = "Ubuntu 22.04 server 64bit"

# huaweicloud_access_key / huaweicloud_secret_key: usar env o fichero no versionado
```
