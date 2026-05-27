# Stage 02 - IAM and RBAC

## Objetivo

Establecer el control de acceso base en Huawei Cloud para la landing zone:

- perfiles `admin`, `developer` y `readonly`
- policies custom por perfil/entorno
- asignacion de permisos por proyecto
- creacion de usuarios IAM y membresia de grupos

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

## Como funciona este stage

Este stage consume el modulo `modules/iam` y crea:

- Grupos IAM:
  - `acme-<region>-<env>-admin`
  - `acme-<region>-<env>-developer`
  - `acme-<region>-<env>-readonly`
- Policies custom (tipo `AX`) desde templates en `modules/iam/tpl/`:
  - `admin`
  - `developer_dev`
  - `developer_prod`
  - `readonly`
- Asignaciones grupo/policy por `project_id`:
  - `admin` en todos los proyectos definidos
  - `developer_dev` en `eu_dev`
  - `developer_prod` en `eu_prod` y `us_prod`
  - `readonly` en todos los proyectos definidos
- Usuarios IAM opcionales (`create_users = true`) y membresia a grupos:
  - admin: `vroquet`, `obendicho`
  - developer: `iguillen`, `lmateos`, `mvidal`

## Archivos del stage

- `versions.tf`: versiones y backend remoto (`s3` compatible OBS)
- `backend.hcl`: config de state remoto OBS
- `providers.tf`: provider Huawei (`region`, `access_key`, `secret_key`)
- `variables.tf`: entradas del stage
- `locals.tf`: tags globales
- `main.tf`: llamada al modulo `modules/iam`
- `outputs.tf`: salida de nombres de perfiles IAM
- `terraform.tfvars`: valores concretos del entorno

## Entradas principales (`terraform.tfvars`)

- `environment`, `region`, `owner`, `cost_center`
- `domain_id`
- `project_ids` (`eu_prod`, `eu_dev`, `us_prod`)
- `group_members`
- `create_users` (actualmente en `true`)
- `user_full_names` para descripcion legible de usuarios

Importante:

- Las credenciales AK/SK deben gestionarse preferentemente por variables de entorno.
- Si se usan en `terraform.tfvars`, no deben commitearse.

## Ejecucion operativa

1. Inicializar backend remoto:

   `terraform init -reconfigure -backend-config=backend.hcl`
2. Revisar cambios:

   `terraform plan -var-file=terraform.tfvars`
3. Aplicar:

   `terraform apply -var-file=terraform.tfvars`
4. Validar convergencia:

   `terraform plan -var-file=terraform.tfvars` (debe dar `No changes`)

## Estado actual

- Stage aplicado en Huawei Cloud.
- Recursos IAM creados y gestionados por Terraform:
  - grupos
  - policies custom
  - asignaciones de policy a proyecto
  - usuarios
  - membresias de grupos
- Refactor de policies completado a `modules/iam/tpl/*.json.tftpl`.
- `terraform plan` en estado convergente (`No changes`).

## Checklist

- [x] Perfiles `admin`, `developer`, `readonly` definidos.
- [x] Policies custom separadas por perfil/entorno.
- [x] Asignaciones por proyecto aplicadas.
- [x] Usuarios IAM creados y asociados a grupos.
- [x] Descripcion de usuarios con nombre completo.
- [x] Plan convergente (`No changes`).

## Pendientes recomendados

- Mover AK/SK a variables de entorno y rotar claves actuales.
- Reemplazar `us_prod` temporal por `project_id` real de US cuando exista.
- Definir governance de reseteo/entrega de passwords iniciales de usuarios.