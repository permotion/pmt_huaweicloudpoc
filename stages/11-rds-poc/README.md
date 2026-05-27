# Stage 11 — RDS PoC (MySQL)

Terraform para una instancia **RDS MySQL** de prueba, enlazada al estado remoto de **03-network** (VPC, subred principal, AZ, CIDR).

## Objetivo

Validar creación de RDS en Huawei Cloud con EPS, security group mínimo y backup básico, sin acoplar el workload a Kubernetes.

## Subred (PoC rápida)

Por defecto se usa **`network_subnet_ids[rds_network_domain]`** del stage **03** (subred **principal** del dominio, p. ej. `eu-dev`). Es la opción más simple para una PoC: misma VPC y rutas que el resto del landing zone.

Para producción o endurecimiento, conviene una subred **data** dedicada (documentado en **04-dmz-subnets** como evolución); puedes forzar otra subred con `rds_subnet_id`.

## Prerrequisitos

| Orden | Stage | Condición |
| --- | --- | --- |
| 1 | `03-network` | Aplicado; el state referenciado por `network_state_key` expone `network_vpc_ids`, `network_subnet_ids`, `network_subnet_availability_zones`, `network_vpc_cidrs` para el dominio elegido. |

## Backend y credenciales

- Copia `eu-dev.tfvars.example` a un fichero local de variables (p. ej. `eu-dev.tfvars`, ignorado por git si coincide con `*.tfvars` del `.gitignore`).
- `terraform init -backend-config=backend-eu-dev.hcl`
- Perfil `huawei` en `~/.aws/credentials` para el bucket de estado (mismo patrón que stages 06–09).
- AK/SK del provider vía `TF_VAR_huaweicloud_access_key` / `TF_VAR_huaweicloud_secret_key` (no commitear claves).

## Tipo de instancia, tamaño y zona horaria

- **Modo:** `rds_instance_mode` (por defecto `single`) se usa en el datasource de flavors y debe coincidir con el tipo “Single” de consola.
- **vCPU / memoria:** con `rds_flavor` vacío, `data.huaweicloud_rds_flavors` filtra por `rds_flavor_vcpus` y `rds_flavor_memory` (por defecto **2** y **4** GB) más la AZ de la subred. Si no hay coincidencias en tu región, define **`rds_flavor`** con el nombre exacto de consola.
- **Zona horaria:** `rds_time_zone` en el recurso RDS (ForceNew). Para MySQL, la API de Huawei admite **solo offsets `UTC±HH:00` en pasos de una hora** (p. ej. **`UTC+02:00`** para Chisinau en horario estándar), no nombres IANA tipo `Europe/Chisinau`; usar IANA suele devolver **DBS.200001**.

## Security group

- Egress IPv4 abierto (comportamiento típico de PoC).
- Ingress **TCP al puerto MySQL** (por defecto 3306): una regla por CIDR. Por defecto solo el **CIDR de la VPC** del dominio (`rds_client_cidr` vacío → `network_vpc_cidrs[rds_network_domain]`).
- Si el **bastión** está en **otra VPC** (p. ej. DMZ `10.30.x` y RDS en `10.31.x`), el tráfico hacia la RDS lleva **IP origen del bastión** (`10.30.2.x`); el SG de la RDS debe permitir **`10.30.0.0/16`** (VPC **eu-prod** en el `terraform.tfvars` del **03**). No hace falta “abrir el puerto 3306 en la subred”: las subredes no filtran por puerto; controlan **rutas** y a veces **NACLs**; el filtro habitual aquí es el **security group** de la RDS.
- Configura **`rds_mysql_client_peer_domains = ["eu-prod"]`** (recomendado: lee el CIDR del state **03**) o **`rds_mysql_extra_client_cidrs = ["10.30.0.0/16"]`** manualmente. Sin eso, `nc` desde el bastión hace **timeout** aunque el **VPC peering** y las **rutas** del **03** estén bien.
- El SG del bastión (**05** / `ecs-dmz-multiport`) ya tiene **egress** a `0.0.0.0/0`; no suele ser necesario abrir nada extra en la DMZ para salida TCP.

### Checklist si sigue timeout tras `apply`

1. `terraform output rds_mysql_ingress_cidrs` debe incluir **`10.31.0.0/16`** y **`10.30.0.0/16`** (o los CIDR reales de tus outputs **03**).
2. En **03-network**, rutas de peering **eu-prod → 10.31.0.0/16** y **eu-dev → 10.30.0.0/16** (véase `vpc_peering.tf`).
3. Desde el bastión: `ip route get 10.31.1.45` (debe usar interfaz interna, no default vía Internet).
4. Consola Huawei: el SG adjunto a la RDS coincide con el de Terraform y las reglas de ingress están aplicadas.

## Contraseña de administrador (root MySQL)

Define `rds_admin_password` en tu fichero local de variables (p. ej. `eu-dev.tfvars`, ignorado por `*.tfvars` en `.gitignore`). Si la dejas vacía, se crea `random_password` y el valor aparece en el output sensible `rds_admin_password_generated`. Rota la contraseña tras la PoC si la compartiste.

## Comandos

```bash
cd stages/11-rds-poc
terraform init -backend-config=backend-eu-dev.hcl
terraform plan  -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars
```

## Outputs útiles

- `rds_private_ip`, `rds_port`, `rds_subnet_id_used`, `rds_flavor_effective`, `rds_time_zone`, `enterprise_project_id_resolved`, `rds_client_cidr_effective`, `rds_mysql_ingress_cidrs`, `rds_mysql_peer_vpc_cidrs`.

## Limpieza

```bash
terraform destroy -var-file=eu-dev.tfvars
```
