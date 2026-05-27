# Stage 01 - Foundation

## Objetivo

Definir las bases comunes del proyecto Terraform para una sola cuenta Huawei Cloud
multi-region, asegurando control de acceso, estado remoto seguro y trazabilidad.

## Que implementa este stage

Este stage establece la base tecnica comun para el resto de etapas:

- versionado de Terraform y provider Huawei
- convenciones globales de naming/tags
- estructura base de variables/locals
- backend remoto en OBS (S3 compatible) por `backend.hcl`
- configuracion de provider con AK/SK via variables

## Entregables

- Versiones de Terraform y provider Huawei.
- Convenciones de naming y tagging globales.
- Variables globales y `locals` comunes.
- Backend remoto para state con estrategia de locking.
- Modelo IAM minimo para ejecutar Terraform con principio de menor privilegio.
- Baseline de auditoria (retencion de logs 30 dias).

## Dependencias

Ninguna. Esta es la etapa inicial.

## Mapa unico de etapas (carpeta vs orden logico)


| Carpeta                        | Orden logico | Descripcion                                  |
| ------------------------------ | ------------ | -------------------------------------------- |
| `stages/01-foundation`         | 01           | Base Terraform, backend, estandares globales |
| `stages/02-rbac`               | 02           | IAM/RBAC base                                |
| `stages/03-network`            | 03           | Red base                                     |
| `stages/04-dmz-subnets`        | 04           | Subredes DMZ / borde / observabilidad        |
| `stages/05-ecs-workloads`      | 05           | ECS DMZ + ELB demo (opcional; un solo state) |
| `stages/06-cce-subnets`        | 06           | Subredes CCE (workers)                       |
| `stages/07-cce-clusters`       | 07           | Clusters CCE                                 |
| `stages/10-wireguard-dmz-vpn` | 10           | VPN WireGuard sobre ECS DMZ                 |


## Decisiones de arquitectura (acordadas)

- Cuenta unica en Huawei Cloud, despliegue en multiples regiones.
- Regiones iniciales: Europa (Dublin) y America (Oregon).
- Conectividad hibrida: VPN solo si se vuelve necesaria.
- Retencion de logs/auditoria: 30 dias.

## Convenciones globales

### Naming

Patron recomendado:

`<org>-<region>-<env>-<dominio>-<recurso>`

Ejemplos:

- `acme-eu-prod-network-vpc`
- `acme-us-prod-cce-cluster`

### Tags obligatorios

Aplicar en todos los recursos:

- `org = "ACME"`
- `managed_by = "terraform"`
- `environment = "<dev|prod>"`
- `region = "<eu|us>"`
- `domain = "<network|cce|tenant|iam>"`
- `owner = "<equipo_responsable>"`
- `cost_center = "<codigo>"`

## Backend remoto de Terraform

### Objetivo

Evitar estado local y permitir colaboracion segura.

### Patron recomendado

- Guardar `tfstate` en almacenamiento de objetos de Huawei Cloud (equivalente a S3).
- Habilitar versionado y cifrado del bucket/contenedor de estado.
- Implementar locking de estado con un mecanismo distribuido (servicio transaccional o lock compatible).

Si el locking nativo no queda robusto desde el inicio, usar temporalmente un backend
gestionado (por ejemplo, Terraform Cloud) hasta cerrar la estrategia definitiva.

### Estructura de state (key/path)

Separar por stage, region y entorno. Ejemplo:

- `foundation/global/terraform.tfstate`
- `network/eu/prod/terraform.tfstate`
- `network/eu/dev/terraform.tfstate`
- `network/us/prod/terraform.tfstate`
- `cce/eu/prod/terraform.tfstate`
- `cce/eu/dev/terraform.tfstate`
- `cce/us/prod/terraform.tfstate`

## Modelo IAM minimo para Terraform (Fase 1)

### Principios

- No usar credenciales de cuenta root.
- Usar una identidad tecnica dedicada para CI/CD (ejemplo: `svc-terraform`).
- Separar permisos de lectura, plan y apply.
- Todo acceso debe quedar auditado.

### Perfiles iniciales

- `admin`: solo equipo plataforma, alcance completo controlado.
- `developer`: puede ejecutar `plan`; `apply` restringido segun entorno.
- `readonly`: solo lectura de inventario, estado y auditoria.

### Reglas operativas

- Produccion requiere aprobacion explicita antes de `apply`.
- Rotacion periodica de credenciales.
- Secretos fuera de repositorio (variables de entorno o secret manager).

## Auditoria y trazabilidad (30 dias)

- Activar logging de API/acciones administrativas.
- Registrar ejecuciones de `terraform plan/apply` en CI/CD.
- Retener logs minimo 30 dias.
- Mantener trazabilidad de cambios por pull request y aprobacion.

## Definition of Done (Stage 01)

- `required_version` y `required_providers` definidos.
- Naming y tags obligatorios documentados y validados.
- Backend remoto de state definido, con cifrado y versionado.
- Estrategia de locking aprobada y testeada.
- Identidad tecnica Terraform creada con permisos minimos.
- Politica de auditoria/logging con retencion 30 dias activa.
- Guia de uso para Stage 02 disponible.

## Archivos base Terraform (implementados en este stage)

- `versions.tf`
- `providers.tf`
- `variables.tf`
- `locals.tf`
- `backend.hcl`
- `terraform.tfvars`

## Flujo de ejecucion validado

1. `terraform init -reconfigure -backend-config=backend.hcl`
2. `terraform validate`
3. `terraform plan -var-file=terraform.tfvars`

Resultado esperado: configuracion valida y plan sin cambios en este stage base.

## Uso rapido

1. Completar valores reales en `terraform.tfvars` (archivo local no versionado) o usar variables de entorno.
2. Ajustar `backend.hcl` con bucket/key/endpoint OBS segun la cuenta Huawei.
3. Inicializar backend:
  `terraform init -backend-config=backend.hcl`
4. Validar configuracion:
  `terraform validate`

## Checklist

- Definir `required_version` y `required_providers`.
- Definir estructura base de `locals` y tags globales obligatorios.
- Crear convencion de naming por `region/env/domain`.
- Documentar backend remoto de state (bucket, key, cifrado, versionado).
- Configurar backend remoto OBS en `backend.hcl` y validar `terraform init`.
- Definir e implementar mecanismo de state locking robusto para ejecuciones concurrentes.
- Crear identidad tecnica `svc-terraform` con acceso programatico.
- Definir flujo `plan/apply` con aprobacion para prod.
- Activar auditoria y retencion de logs por 30 dias.
- Publicar guia de handoff para Stage 02 (RBAC).

## Estado actual y pendientes reales

### Completado en repositorio

- Estructura base Terraform creada (`versions.tf`, `providers.tf`, `variables.tf`, `locals.tf`).
- Archivos operativos creados (`backend.hcl`, `terraform.tfvars`).
- Estandares de naming, tagging y separacion de state documentados.
- Backend OBS funcionando con `terraform init -reconfigure -backend-config=backend.hcl`.
- `terraform validate` y `terraform plan -var-file=terraform.tfvars` ejecutados sin cambios.
- Stage 02 (RBAC) habilitado sobre esta base y convergente.

### Pendiente en cuenta Huawei (fuera de repo)

- Definir mecanismo de locking robusto para state.
- Activar logs de auditoria con retencion de 30 dias.

### Nota sobre backend OBS y locking

- Terraform usa backend `s3` en modo compatibilidad para OBS.
- La region del backend debe ser un valor AWS valido y se acompana con `endpoints.s3` de OBS.
- Si tu version de Terraform no soporta `use_lockfile` en backend `s3`, no usar ese argumento y definir locking externo (por ejemplo, Terraform Cloud) para ejecuciones concurrentes.

## Orden recomendado de ejecucion de etapas

Para este proyecto se acuerda ejecutar etapas en este orden:

1. `01-foundation`
2. `02-rbac`
3. `03-network`
4. `04-dmz-subnets`
5. `05-ecs-workloads` (opcional)
6. `06-cce-subnets`
7. `07-cce-clusters`
8. `08-ingress-platform`
9. `09-apigateway-edge`
10. `10-wireguard-dmz-vpn`