# Stage 07 — CCE Clusters

## Indice

- [Objetivo](#objetivo)
- [Estado actual (hecho)](#estado-actual-hecho)
- [Integracion 06 -> 07](#integracion-06---07)
- [Multi-AZ en eu-dev](#multi-AZ-en-eu-dev)
- [Variables clave](#variables-clave)
- [Separacion por region y entorno](#separacion-por-region-y-entorno)
- [Despliegue real eu-dev](#despliegue-real-eu-dev)
- [Sintomas en Kubernetes: addons en Pending por memoria](#sintomas-en-kubernetes-addons-en-pending-por-memoria)
- [Runbook: cambio de flavor del node pool (Huawei + Terraform)](#runbook-cambio-de-flavor-del-node-pool-huawei--terraform)
- [Acceso kubectl por tunel SSH](#acceso-kubectl-por-tunel-ssh)
- [Solo conexion kubectl](#solo-conexion-kubectl-sin-terraform)
- [ELB privado para el stage 08](#elb-privado-para-el-stage-08)
- [Pendiente](#pendiente)

## Objetivo

Crear clusters CCE por dominio y preparar la base para exponer workloads via **ELB privado + API Gateway** en el siguiente stage.

## Estado actual (hecho)

- `07` consume `terraform_remote_state` de **03-network** y **06-cce-subnets**.
- El modulo `modules/cce` ya soporta:
  - `cluster_subnet_id`
  - `node_pools` por dominio (mapa)
  - `key_pair` o `password` para workers (requisito Huawei).
- Variable **`node_pool_flavor_overrides`** en el stage root para migraciones de flavor pool a pool (ver [runbook](#runbook-cambio-de-flavor-del-node-pool-huawei--terraform)).
- Outputs vigentes:
  - `cce_cluster_ids`
  - `cce_node_pool_ids`
  - `cce_integration_segments_used`

## Integracion 06 -> 07

Para cada dominio en `var.cce_cluster_domains`:

1. `vpc_id` se obtiene de **03**.
2. Segmentos CCE (`cce-101a`, `cce-101b`, ...) se leen de **06**.
3. `cluster_subnet_id` usa el primer segmento ordenado.
4. Se crea un `huaweicloud_cce_node_pool` por cada segmento del 06, con AZ/subnet alineadas.
5. Si un dominio no tiene segmentos en 06, hay fallback a la subred principal del 03.

## Multi-AZ en eu-dev

Con `06` definido en dos segmentos (`cce-101a`, `cce-101b`) y `cce_cluster_domains = ["eu-dev"]`:

- 1 cluster CCE `eu-dev`.
- 2 node pools:
  - `...-nodes-cce-101a` (AZ `eu-west-101a`)
  - `...-nodes-cce-101b` (AZ `eu-west-101b`)

En Terraform, cada combinacion dominio+segmento corresponde a una clave del recurso:

```text
module.cce.huaweicloud_cce_node_pool.domain["eu-dev/cce-101a"]
module.cce.huaweicloud_cce_node_pool.domain["eu-dev/cce-101b"]
```

## Variables clave

| Variable | Uso |
| --- | --- |
| `network_state_key` | State OBS de `03-network`. |
| `cce_subnets_state_key` | State OBS de `06-cce-subnets` (dev o prod segun entorno). |
| `cce_cluster_domains` | Dominios a desplegar (p. ej. `["eu-dev"]`). |
| `cluster_flavor_id` / `cluster_version` | Sizing/version del control plane CCE. |
| `node_pool_flavor_id` / `node_pool_os` | Sizing/OS por defecto de **todos** los node pools del dominio. |
| `node_pool_flavor_overrides` | Mapa `"<dominio>/<segmento>"` → flavor (p. ej. `"eu-dev/cce-101a"`). Opcional; sirve para **no** cambiar el flavor de todos los pools a la vez durante una migracion (ver runbook). |
| `node_pool_key_pair` / `node_pool_password` | Acceso a nodos (uno de los dos obligatorio). |

## Separacion por region y entorno

Este stage queda preparado para un cluster por combinacion `region + env` con state aislado:

- `backend-eu-dev.hcl` + `eu-dev.tfvars` -> cluster `eu-dev`
- `backend-eu-prod.hcl` + `eu-prod.tfvars` -> cluster `eu-prod`
- `backend-us-prod.hcl` + `us-prod.tfvars` -> cluster `us-prod`

Comandos ejemplo:

```bash
# EU dev
terraform init -reconfigure -backend-config=backend-eu-dev.hcl
terraform plan  -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars

# EU prod
terraform init -reconfigure -backend-config=backend-eu-prod.hcl
terraform plan  -var-file=eu-prod.tfvars
terraform apply -var-file=eu-prod.tfvars

# US prod
terraform init -reconfigure -backend-config=backend-us-prod.hcl
terraform plan  -var-file=us-prod.tfvars
terraform apply -var-file=us-prod.tfvars
```

Para añadir nuevos clusters en el futuro (por ejemplo `eu-qa`), replica el patron: nuevo `backend-<region>-<env>.hcl` + nuevo `<region>-<env>.tfvars` + dominio en `cce_cluster_domains`.

## Despliegue real eu-dev

Ejecucion confirmada:

- Cluster creado: `eu-dev`
- Node pools creados por segmento:
  - `cce-101a`
  - `cce-101b`
- Outputs observados:
  - `cce_cluster_ids["eu-dev"]`
  - `cce_node_pool_ids["eu-dev"]["cce-101a"]`
  - `cce_node_pool_ids["eu-dev"]["cce-101b"]`
  - `cce_integration_segments_used["eu-dev"] = ["cce-101a","cce-101b"]`

### Incidencias resueltas durante apply

1. `key_pair/password` obligatorio en node pool Huawei:
   - solucion: variables `node_pool_key_pair` / `node_pool_password`.
2. `Data volume needed for non-local-disk flavor`:
   - solucion: bloque `data_volumes` en `modules/cce`.
3. `Data volume size must between 100 and 32768`:
   - solucion: `node_pool_data_volume_size = 100` (minimo valido en este caso).

## Sintomas en Kubernetes: addons en Pending por memoria

Si los workers son **demasiado pequeños** para las **requests** de los addons de CCE (CoreDNS, Everest CSI, `icagent`, etc.), los pods quedan en **`Pending`** y el scheduler informa **Insufficient memory**.

### Como diagnosticar

```bash
kubectl get pods -A --field-selector=status.phase=Pending
kubectl describe pod -n kube-system <nombre-pod>
```

En **Events** suele aparecer: `0/X nodes are available: ... Insufficient memory`.

### Confirmar capacidad del nodo

```bash
kubectl describe nodes | egrep '^Name:|Allocatable:|^\s*(cpu|memory):'
```

Compara **memory en Allocatable** con las **requests** del pod (p. ej. CoreDNS con `512Mi` Guaranteed). Si **Allocatable** es inferior a lo que piden los addons del sistema, no habra scheduling estable.

### Remedio de infraestructura

Subir el **flavor del node pool** (mas RAM por ECS), aplicando el [runbook de cambio de flavor](#runbook-cambio-de-flavor-del-node-pool-huawei--terraform) — Huawei **no** permite cambiar `flavor_id` in-place; hay que recrear cada pool con Terraform como se documenta abajo.

No se recomienda reducir requests de addons gestionados por CCE a mano: se pierde en upgrades o se regeneran.

## Runbook: cambio de flavor del node pool (Huawei + Terraform)

Este runbook documenta el comportamiento real del **provider Terraform HuaweiCloud** (`huaweicloud` **~> 1.91** en `versions.tf`) y la variable **`node_pool_flavor_overrides`** introducida en este stage para migrar **un pool cada vez** sin romper el `plan`.

### Contexto: limitaciones de Huawei y del provider

| Hecho | Consecuencia |
| --- | --- |
| La API CCE **no** permite **actualizar** `flavor_id` de un node pool existente. | Un `terraform apply` que solo cambie `node_pool_flavor_id` en codigo para un pool ya creado puede fallar con `flavor_id can't be updated`. |
| El provider valida ese cambio durante el **plan** (refresh del estado). | Falla **incluso** con `terraform apply -replace='...'`: a veces no distingue replace de update a nivel de validacion. |
| La misma validacion puede ejecutarse en **`terraform destroy -target`**. | Si el **tfvars** declara un flavor **distinto** al que hay **en Huawei** para ese pool, el plan aborta **antes** de destruir el recurso. |

Conclusion: para cada pool hay que separar **dos momentos de configuracion**:

1. **Destroy** del pool antiguo con un **tfvars que coincida con la realidad en Huawei** (sin pedir todavia el flavor nuevo para ese pool).
2. **Apply** que **crea** el pool nuevo con el flavor objetivo (operacion **create**, no update sobre el ID antiguo).

La variable **`node_pool_flavor_overrides`** permite que un segmento concreto use otro flavor sin cambiar `node_pool_flavor_id` para **todos** los segmentos a la vez (evita que el plan intente pasar dos pools de medium a large simultaneamente).

Claves del mapa: **`"<dominio>/<segmento-cce>"`**, por ejemplo **`eu-dev/cce-101a`**, alineado con los segmentos del stage **06**.

### Credenciales y backend

- **AK/SK:** usar `export TF_VAR_huaweicloud_access_key` y `export TF_VAR_huaweicloud_secret_key`. **No** commitear secretos en `*.tfvars`.
- **Backend OBS:** los `backend-*.hcl` suelen usar `profile = "huawei"`; coherente con `~/.aws/credentials`.

### Ejemplo objetivo

Subir workers de **`s6.medium.2`** a **`s6.large.2`** en un cluster `eu-dev` con dos pools **`cce-101a`** y **`cce-101b`**.

Comprobar en la consola Huawei el **nombre exacto** del flavor en la region (`eu-west-101`).

---

### Paso A — migrar el pool `cce-101a`

**A1 — Destruir el pool antiguo (tfvars alineado con Huawei: ambos pools medium)**

En `eu-dev.tfvars`:

```hcl
node_pool_flavor_id        = "s6.medium.2"
node_pool_flavor_overrides = {}
```

```bash
cd stages/07-cce-clusters
terraform destroy -var-file=eu-dev.tfvars \
  -target='module.cce.huaweicloud_cce_node_pool.domain["eu-dev/cce-101a"]'
```

**A2 — Crear el pool nuevo en flavor grande**

Editar `eu-dev.tfvars`:

```hcl
node_pool_flavor_id = "s6.medium.2"
node_pool_flavor_overrides = {
  "eu-dev/cce-101a" = "s6.large.2"
}
```

(`cce-101b` sigue tomando **medium** desde `node_pool_flavor_id`.)

```bash
terraform apply -var-file=eu-dev.tfvars
```

**Efecto:** solo se **crea** `cce-101a` con `s6.large.2`. Hay un periodo en que solo existe el pool `cce-101b`; pods pueden moverse al otro AZ.

---

### Paso B — migrar el pool `cce-101b`

**Precondicion:** en Huawei, `cce-101a` ya esta desplegado con **`s6.large.2`** y Terraform state refleja ese pool nuevo.

**B1 — Destruir `cce-101b` sin diff ilegal de flavor**

```hcl
node_pool_flavor_id = "s6.medium.2"
node_pool_flavor_overrides = {
  "eu-dev/cce-101a" = "s6.large.2"
}
```

- `cce-101a` → large (override).
- `cce-101b` → medium (valor por defecto).

```bash
terraform destroy -var-file=eu-dev.tfvars \
  -target='module.cce.huaweicloud_cce_node_pool.domain["eu-dev/cce-101b"]'
```

**B2 — Estado final y creacion de `cce-101b` en large**

```hcl
node_pool_flavor_id        = "s6.large.2"
node_pool_flavor_overrides = {}
```

```bash
terraform apply -var-file=eu-dev.tfvars
```

Terraform **crea** `cce-101b` en **large**; `cce-101a` ya coincide con **large** y no requiere update de flavor.

---

### Paso C — configuracion estable en tfvars

Cuando ambos pools esten en el flavor objetivo:

```hcl
node_pool_flavor_id        = "s6.large.2"
node_pool_flavor_overrides = {}
```

### Tabla resumen de estados del tfvars (eu-dev, dos segmentos)

| Fase | `node_pool_flavor_id` | `node_pool_flavor_overrides` | Comando Terraform |
| --- | --- | --- | --- |
| A1 | `s6.medium.2` | `{}` | `destroy -target ...["eu-dev/cce-101a"]` |
| A2 | `s6.medium.2` | `"eu-dev/cce-101a"` → large | `apply` |
| B1 | `s6.medium.2` | `"eu-dev/cce-101a"` → large | `destroy -target ...["eu-dev/cce-101b"]` |
| B2 / C | `s6.large.2` | `{}` | `apply` |

### Errores frecuentes

| Error o situacion | Causa probable | Accion |
| --- | --- | --- |
| `flavor_id can't be updated` en plan/destroy/replace | El tfvars pide un flavor distinto al estado **real** en Huawei para algun pool. | Ajustar tfvars al [paso](#paso-a--migrar-el-pool-cce-101a) correcto (A1 vs A2 vs B1 vs B2). |
| Plan falla en **dos** pools a la vez | Subiste `node_pool_flavor_id` a large para todos mientras un pool sigue medium en la nube. | Usar `node_pool_flavor_overrides` para **un** pool o mantener base medium hasta terminar migraciones. |
| `terraform apply -replace=...` sigue fallando | Limitacion/validacion del provider en la version usada. | Usar **destroy -target** + **apply** como en este runbook. |

### Validacion tras el cambio

```bash
kubectl get nodes -o wide
kubectl describe node <nodo> | egrep 'Allocatable:|memory'
kubectl get pods -n kube-system -o wide
```

**Nota sobre `-replace`:** si una version futura del provider permite planificar el reemplazo sin validar como update, `terraform apply -replace='...'` podria simplificar el flujo; mientras el error aparezca en el plan, usar el runbook A1/A2 y B1/B2.

## Acceso kubectl por tunel SSH

Contexto: el kubeconfig interno del cluster apunta a IP privada (`<CCE_API_PRIVATE_IP>:5443`) no enrutable desde laptop sin salto.

Flujo usado y validado:

```bash
# 1) Abrir tunel desde laptop a ECS DMZ (que si llega al API privado)
ssh -i <YOUR_KEYPAIR>.pem \
  -o ExitOnForwardFailure=yes \
  -Nf \
  -L 5443:<CCE_API_PRIVATE_IP>:5443 \
  root@<EIP_DMZ>

# 2) Usar kubeconfig interno
export KUBECONFIG=~/.kube/eu-dev-internal.yaml
kubectl config use-context internal

# 3) Cambiar server al loopback del tunel y conservar SNI/cert target real
kubectl config set-cluster internalCluster --server=https://127.0.0.1:5443
kubectl config set-cluster internalCluster --tls-server-name=<CCE_API_PRIVATE_IP>

# 4) Validar
kubectl get nodes -o wide
```

Validacion de red previa (desde ECS DMZ):

```bash
nc -vz <CCE_API_PRIVATE_IP> 5443
curl -vk https://<CCE_API_PRIVATE_IP>:5443/version
```

`401 Unauthorized` en `curl /version` es esperado sin credenciales kubectl y confirma alcance del API server.

## Solo conexion kubectl (sin Terraform)

Si el cluster ya esta creado, no hace falta volver a ejecutar `terraform` para conectarte. Pasos minimos:

```bash
# 1) Tunel SSH laptop -> ECS DMZ -> API privado CCE
ssh -i ~/.ssh/<YOUR_KEYPAIR>.pem \
  -o ExitOnForwardFailure=yes \
  -Nf \
  -L 5443:<CCE_API_PRIVATE_IP>:5443 \
  root@<DMZ_EIP>

# 2) Kubeconfig interno
export KUBECONFIG=~/.kube/eu-dev-internal.yaml
kubectl config use-context internal

# 3) Reescribir endpoint al loopback del tunel
kubectl config set-cluster internalCluster --server=https://127.0.0.1:5443
kubectl config set-cluster internalCluster --tls-server-name=<CCE_API_PRIVATE_IP>

# 4) Validar acceso
kubectl get nodes -o wide
kubectl get pods -A
```

Para cerrar el tunel:

```bash
pkill -f "5443:<CCE_API_PRIVATE_IP>:5443"
```

## ELB privado para el stage 08

Este stage no crea API Gateway. Su rol para exposición es dejar el cluster listo para que:

- en **08-ingress-platform** se cree/gestione el ELB privado del ingress controller,
- y en **09-apigateway-edge** ese ELB privado sea backend del API Gateway.

Patron objetivo:

`Internet -> API Gateway (09) -> ELB privado (08) -> Ingress/Service en CCE (07)`.

## Pendiente

- Añadir recursos Kubernetes/Ingress para crear explícitamente ELB privado (en stack/app layer).
- Completar despliegue `eu-prod`.
- Definir stack regional para `us-prod`.
- Acceso operativo privado/punto de entrada VPN pasa a stage 10 (`10-wireguard-dmz-vpn`).
