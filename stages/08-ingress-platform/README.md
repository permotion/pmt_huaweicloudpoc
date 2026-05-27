# Stage 08 — Ingress Platform

Este documento describe el **stage 08** con el mayor detalle posible: arquitectura, prerrequisitos, ejecución de Terraform y Helm, **túneles SSH** usados para llegar a recursos privados, **pruebas de validación** y una sección de **incidentes conocidos** resueltos durante el despliegue real en `eu-dev`.

## Índice

- [Objetivo y alcance](#objetivo-y-alcance)
- [Arquitectura y tráfico](#arquitectura-y-tráfico)
- [Prerrequisitos](#prerrequisitos)
- [Credenciales y backend Terraform](#credenciales-y-backend-terraform)
- [Parte 1 — ELB privado (Terraform)](#parte-1--elb-privado-terraform)
- [Parte 2 — Acceso al API de Kubernetes (túnel SSH para kubectl)](#parte-2--acceso-al-api-de-kubernetes-túnel-ssh-para-kubectl)
- [Parte 3 — Ingress Controller con Helm](#parte-3--ingress-controller-con-helm)
- [Parte 4 — Vincular el Service al ELB (anotación `kubernetes.io/elb.id`)](#parte-4--vincular-el-service-al-elb-anotación-kubernetesioelbid)
- [Parte 5 — Aplicación de prueba (Kustomize)](#parte-5--aplicación-de-prueba-kustomize)
- [Parte 6 — Prueba HTTP hacia el ELB privado (segundo túnel opcional)](#parte-6--prueba-http-hacia-el-elb-privado-segundo-túnel-opcional)
- [Checklist de pruebas ejecutadas](#checklist-de-pruebas-ejecutadas)
- [Incidentes conocidos y soluciones](#incidentes-conocidos-y-soluciones)
- [Relación con otros stages](#relación-con-otros-stages)
- [Archivos relevantes en el repositorio](#archivos-relevantes-en-el-repositorio)

## Objetivo y alcance

**Objetivo:** disponer dentro de CCE de la capa de entrada HTTP(S) para workloads:

- Un **Ingress Controller** (en este repo se documenta **ingress-nginx** vía Helm).
- Un **Service** tipo `LoadBalancer` que, en Huawei Cloud, se apoya en un **ELB**; en este diseño el ELB es **privado** (VIP en subred CCE) y se crea de forma declarativa en **Terraform** en este mismo stage.
- Un contrato de red claro: **VIP privada del ELB** como front del ingress dentro de la VPC; el **API Gateway público** (stage **09**) quedará delante en otro diseño.

**Qué incluye este stage:** Terraform para el ELB + documentación/artefactos para Helm y manifiestos de prueba.

**Qué no incluye:** API Gateway (stage **09**), namespaces de tenants (stage **10**).

## Arquitectura y tráfico

Flujo objetivo a medio plazo (al completar el edge):

```text
Internet  →  API Gateway (09)  →  ELB privado (08)  →  Ingress / Services  →  Pods (07)
```

En el estado actual documentado para `eu-dev`, el foco es:

1. **API server de CCE** en IP **privada** (ej. `<CCE_API_PRIVATE_IP>:5443`): accesible desde subredes enrutadas (p. ej. DMZ tras **VPC peering** 03) y desde el portátil mediante **túnel SSH** vía bastión.
2. **ELB de ingress** con **VIP privada** (el valor exacto sale de `terraform output`, p. ej. `<VIP_ELB_PRIVADA>`): el controlador de ingress registra listeners/backends en Huawei; las pruebas HTTP usan esa VIP (desde una VM con ruta o mediante **otro túnel** desde el portátil).

Para el diagrama de contexto CCE + DMZ + peering, véase también [Stage 07 — CCE Clusters](../07-cce-clusters/README.md).

## Prerrequisitos

| Orden | Stage | Condición |
| --- | --- | --- |
| 1 | `03-network` | VPC y enrutamiento correctos; si el bastión está en otra VPC, **VPC peering** y rutas bidireccionales aplicadas. |
| 2 | `06-cce-subnets` | Outputs con `cce_subnet_ids_by_domain` que incluyan el dominio (p. ej. `eu-dev`) y los segmentos (`cce-101a`, ...). |
| 3 | `07-cce-clusters` | Cluster creado; nodos en estado `Ready`; kubeconfig interno disponible. |
| 4 | Acceso operativo | `kubectl` funciona (típicamente **túnel SSH** o VPN desde el puesto de trabajo). |

Validaciones de red útiles **antes** del 08 (desde el ECS DMZ / bastión, hacia el API server; IP y puerto son los de tu kubeconfig interno):

```bash
nc -vz <IP_API_PRIVADA_CCE> 5443
curl -vk https://<IP_API_PRIVADA_CCE>:5443/version
```

- **`401 Unauthorized`** en `/version` **sin** token de cliente es **normal**: confirma que el TCP y TLS hasta el API responden; no indica fallo de peering.

## Credenciales y backend Terraform

- **Backend OBS (S3-compatible):** el fichero `backend-eu-dev.hcl` usa `profile = "huawei"`. Asegura en `~/.aws/credentials` un perfil con las claves del bucket de estado (mismo patrón que otros stages).
- **Provider Huawei:** no commitees AK/SK en `*.tfvars`. Usa variables de entorno:

```bash
export TF_VAR_huaweicloud_access_key="**AK**"
export TF_VAR_huaweicloud_secret_key="**SK**"
```

- **Región:** alinear con el resto del stack (p. ej. `eu-west-101` en `eu-dev.tfvars`).

## Parte 1 — ELB privado (Terraform)

### Qué crea este módulo

Por cada entrada en `ingress_domains` se crea un `huaweicloud_lb_loadbalancer` **privado**, con la VIP en el segmento de subred CCE elegido (`default_ingress_elb_subnet_segment` o `ingress_elb_subnet_segment_by_domain`).

**Detalle importante (Huawei):** el `vip_subnet_id` del ELB debe usar el **Neutron `ipv4_subnet_id`** de la subred. El código resuelve `data.huaweicloud_vpc_subnet` y usa `coalesce(ipv4_subnet_id, id)` para evitar el error *subnet ... could not be found* cuando se pasaba solo el ID “lógico” de subred incorrecto.

### Comandos (eu-dev)

```bash
cd stages/08-ingress-platform

terraform init -reconfigure -backend-config=backend-eu-dev.hcl
terraform plan  -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars
```

### Outputs que debes guardar

```bash
terraform output ingress_private_elb_ids_by_domain
terraform output ingress_private_elb_vips_by_domain
terraform output ingress_private_elb_subnet_segments_by_domain
terraform output ingress_k8s_service_annotations_by_domain
```

- **`ingress_private_elb_ids_by_domain`:** mapa `eu-dev` → **ID del ELB**; es el valor que hay que poner en la anotación **`kubernetes.io/elb.id`** del Service del ingress controller.
- **`ingress_private_elb_vips_by_domain`:** VIP **privada** para pruebas curl y para el stage **09** (backend interno).

### Comprobaciones en consola Huawei (opcional)

Tras el `apply`, verifica que el ELB existe, es de tipo interno/privado según tu diseño y que la VIP cae en el CIDR esperado del dominio `eu-dev`.

## Parte 2 — Acceso al API de Kubernetes (túnel SSH para kubectl)

El API server del cluster CCE expone típicamente una **IP privada** no enrutable desde Internet. El flujo validado en este proyecto:

1. **Portátil** abre **SSH** al **bastión** (ECS en DMZ con EIP).
2. El túnel reenvía un puerto local al **`host:puerto` del API server en la red donde el bastión sí tiene ruta** (tras peering: suele ser alcanzable).

### Sintaxis correcta del túnel (API)

**Orden de argumentos:** las opciones `-L` deben ir **antes** del usuario/hostname del salto; no insertes `-o` **después** de `-L` si la shell interpreta mal la línea (error *Bad local forwarding specification '-o'*).

```bash
ssh -i ~/.ssh/<YOUR_KEYPAIR>.pem \
  -o ExitOnForwardFailure=yes \
  -N \
  -L 5443:<IP_API_PRIVADA>:5443 \
  root@<EIP_BASTION>
```

Notas:

- **`-N`:** no abre shell interactiva; solo forwarding (adecuado para scripts).
- Sin **`-f`:** el proceso queda en primer plano; puedes añadir `-f` para background si lo prefieres (entonces anota el PID para matarlo después).
- Sustituye `<IP_API_PRIVADA>` por la IP del `server` en el kubeconfig **interno** del cluster (ej. `<CCE_API_PRIVATE_IP>`).
- La **clave** debe ser la autorizada en el bastión; si pide password de `root` suele ser **clave incorrecta** o usuario equivocado.

### Ajuste del kubeconfig (obligatorio con túnel)

El cliente debe hablar con **localhost** en el puerto local, pero el **certificado/SNI** del API sigue siendo el de la IP interna:

```bash
export KUBECONFIG=~/.kube/eu-dev-internal.yaml
kubectl config use-context internal   # o el nombre de contexto que entregue CCE

kubectl config set-cluster internalCluster --server=https://127.0.0.1:5443
kubectl config set-cluster internalCluster --tls-server-name=<IP_API_PRIVADA>
```

### Pruebas mínimas de kubectl

```bash
kubectl get nodes -o wide
kubectl get pods -A
```

Si obtienes **`i/o timeout`**, el tráfico no está llegando: revisa túnel activo, IP/puerto, peering y reglas de seguridad. Si ves HTML de **Burp** o proxy, lee la sección [Puerto local ocupado por proxy (Burp)](#puerto-local-ocupado-por-proxy-burp).

### Cerrar el túnel del API

Si usaste foreground, `Ctrl+C`. Si background con `-f`:

```bash
pkill -f "5443:<IP_API_PRIVADA>:5443"
```

(Ajusta el patrón al puerto local que hayas elegido.)

## Parte 3 — Ingress Controller con Helm

### Repositorio y namespace

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

kubectl create namespace ingress-nginx --dry-run=client -o yaml | kubectl apply -f -
```

### Instalación inicial (valores mínimos por CLI)

Útil para la primera prueba; luego se recomienda consolidar con fichero de values (siguiente parte).

```bash
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx \
  --set controller.replicaCount=2 \
  --set controller.ingressClassResource.name=nginx \
  --set controller.ingressClassResource.default=false \
  --set controller.service.type=LoadBalancer
```

### Comprobaciones

```bash
kubectl -n ingress-nginx get deploy,po,svc
kubectl -n ingress-nginx get svc ingress-nginx-controller -o wide
kubectl -n ingress-nginx get events --sort-by=.lastTimestamp
```

Hasta que no exista la anotación correcta del ELB, el Service puede quedar `pending` en el balanceador o no reflejar el ELB deseado (según configuración del cloud-controller).

## Parte 4 — Vincular el Service al ELB (anotación `kubernetes.io/elb.id`)

La integración con el ELB **ya creado** en Terraform se hace anotando el Service del controller:

- Clave: `kubernetes.io/elb.id`
- Valor: ID del ELB del output `ingress_private_elb_ids_by_domain` para `eu-dev`.

### Opción A — Helm con fichero de values (recomendado)

1. Copia `ingress-nginx-values-template.yaml` o edita `ingress-nginx-values-eu-dev.yaml`.
2. Sustituye el ID del ELB por el de **tu** `terraform output` si difiere del ejemplo del repo.

```bash
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx \
  -f ingress-nginx-values-eu-dev.yaml
```

Ejemplo de anotación en values (referencia):

```yaml
controller:
  service:
    type: LoadBalancer
    annotations:
      kubernetes.io/elb.id: "<ELB_ID_DESDE_TERRAFORM>"
```

### Opción B — Patch declarativo con JSON (kustomize/patch)

En `k8s/ingress-nginx-service-patch.json` sustituye `REPLACE_ME_ELB_ID` y aplica:

```bash
sed 's/REPLACE_ME_ELB_ID/<ELB_ID>/' k8s/ingress-nginx-service-patch.json \
  | kubectl -n ingress-nginx patch svc ingress-nginx-controller --type merge --patch-file /dev/stdin
```

### Opción C — Patch inline manual

```bash
kubectl -n ingress-nginx patch svc ingress-nginx-controller \
  -p '{"metadata":{"annotations":{"kubernetes.io/elb.id":"<ELB_ID>"}}}'
```

### Verificación tras enlazar

```bash
kubectl -n ingress-nginx get svc ingress-nginx-controller -o yaml
kubectl -n ingress-nginx describe svc ingress-nginx-controller
```

Debes ver la anotación y, en entornos alineados con el cloud provider, la VIP del ELB coherente con `ingress_private_elb_vips_by_domain`.

## Parte 5 — Aplicación de prueba (Kustomize)

Objetivo: validar **Ingress → Service → Pod** con host de prueba `whoami.dev.internal`.

```bash
kubectl apply -k stages/08-ingress-platform/k8s
kubectl -n demo get pods,svc,ingress -o wide
```

**Orden:** el `kustomization` incluye el namespace; si aplicas manifiestos sueltos, crea primero `demo-namespace.yaml` para evitar *namespaces "demo" not found*.

Prueba desde una máquina con **ruta IP** hacia la **VIP del ELB** (p. ej. el bastión tras peering):

```bash
curl -H "Host: whoami.dev.internal" http://<VIP_ELB_PRIVADA>/
```

La VIP `<VIP_ELB_PRIVADA>` debe coincidir con `terraform output ingress_private_elb_vips_by_domain` para `eu-dev`.

Detalle de manifiestos: véase [k8s/README.md](./k8s/README.md).

## Parte 6 — Prueba HTTP hacia el ELB privado (segundo túnel opcional)

Si desde tu portátil **no** hay ruta hacia el CIDR de la VIP del ELB, puedes abrir un **segundo túnel SSH** a través del mismo bastión:

```bash
ssh -i ~/.ssh/<YOUR_KEYPAIR>.pem \
  -o ExitOnForwardFailure=yes \
  -N \
  -L 18080:<VIP_ELB_PRIVADA>:80 \
  root@<EIP_BASTION>
```

Luego:

```bash
curl -H "Host: whoami.dev.internal" http://127.0.0.1:18080/
```

**Puerto local:** usa **18080** (u otro libre) para no chocar con proxies locales habituales (**8080** suele estar ocupado por Burp — ver sección de incidentes).

## Checklist de pruebas ejecutadas

Checklist alineado con lo validado en el despliegue `eu-dev`:

| # | Área | Prueba | Resultado esperado |
| --- | --- | --- | --- |
| 1 | Red / bastión | `nc -vz <IP_API>:5443` desde DMZ | Conexión establecida |
| 2 | API TLS | `curl -vk https://<IP_API>:5443/version` desde DMZ | HTTP 401 sin credenciales |
| 3 | Túnel + kubectl | `kubectl get nodes` desde portátil con túnel `5443` | Lista de nodos Ready |
| 4 | Helm | Pods del ingress en `Running` | 2 replicas si `replicaCount: 2` |
| 5 | ELB + Service | Anotación `kubernetes.io/elb.id` presente | Service asociado al ELB correcto |
| 6 | App demo | `kubectl -n demo get ingress` | Host `whoami.dev.internal` |
| 7 | HTTP | `curl` con header `Host` hacia VIP ELB | Respuesta HTTP del whoami |

## Incidentes conocidos y soluciones

### Error Terraform: subnet could not be found (ELB)

**Síntoma:** fallo al crear el ELB con referencia de subred incorrecta.

**Causa:** Huawei espera el **`ipv4_subnet_id`** (Neutron) para `vip_subnet_id`.

**Solución:** ya incorporada en `data.tf` / `main.tf` del stage: lookup de subred y `coalesce(ipv4_subnet_id, id)`.

### Error: `VPC.2800` en rutas de peering (Stage 03)

Si al desplegar peering aparece error de **caracteres inválidos** en la descripción de rutas, simplifica el texto del campo `description` en las rutas de peering (detalle en [03-network README](../03-network/README.md)).

### Orden incorrecto en SSH (`Bad local forwarding specification '-o'`)

**Causa:** opciones `-o` mal colocadas respecto a `-L`, o línea copiada fragmentada.

**Solución:** mantén el patrón: `ssh ... -L local:dest:port user@bastion` con todas las opciones `-o` **antes** de `user@host`, o usa una sola línea sin cortes.

### Puerto local ocupado por proxy (Burp)

**Síntoma:** al hacer `curl` a `127.0.0.1:8080` aparece HTML de *Burp Suite* en lugar del balanceador.

**Solución:** libera el puerto o usa **otro puerto local** (p. ej. **18080**) en `-L`.

### kubectl pide contraseña de root en el bastión

**Causa:** clave SSH privada incorrecta o no coincide con la autorizada.

**Solución:** usa la clave PEM correcta del proyecto bastión (p. ej. `ecs-pro-keypair-rsa2048.pem`).

### `kubectl`: namespaces "demo" not found

**Causa:** aplicar deployment antes que el Namespace.

**Solución:** `kubectl apply -k` con el `kustomization` que incluye `demo-namespace.yaml`, o crea el namespace primero.

## Relación con otros stages

- **07:** cluster y kubeconfig; túnel al API documentado allí y reutilizado aquí para Helm y manifiestos.
- **09:** API Gateway público hacia este ELB privado.
- **10:** VPN WireGuard sobre ECS DMZ.

## Archivos relevantes en el repositorio

| Archivo / carpeta | Uso |
| --- | --- |
| `backend-eu-dev.hcl` | Backend OBS dedicado `ingress-platform/eu/dev/...` |
| `eu-dev.tfvars` | Parámetros de entorno (sin secretos en claro; usa `TF_VAR_*`) |
| `main.tf`, `data.tf`, `locals.tf` | ELB privado y resolución de subred |
| `outputs.tf` | IDs de ELB, VIPs y mapa de anotaciones |
| `ingress-nginx-values-eu-dev.yaml` | Values Helm ejemplo para `eu-dev` |
| `ingress-nginx-values-template.yaml` | Plantilla para otros entornos |
| `k8s/` | Namespace demo, whoami, kustomization, patch JSON del Service |

---

*Para el orden global de stages y un resumen breve del stack `eu-dev`, véase el [README principal del repositorio](../../README.md).*

## Anexo A — Contrato 08 -> 09 (interface estable)

Este stage exporta los datos que consume **stage 09**. Mientras este contrato se mantenga, APIG puede enrutar sin cambios de código:

- `ingress_private_elb_ids_by_domain[<dominio>]`: ID del ELB privado para anotar `kubernetes.io/elb.id` del ingress controller.
- `ingress_private_elb_vips_by_domain[<dominio>]`: VIP privada (`<VIP_ELB_PRIVADA>`) usada por APIG channel member.
- `ingress_private_elb_subnet_segments_by_domain[<dominio>]`: segmento/subred donde vive la VIP.
- `ingress_k8s_service_annotations_by_domain[<dominio>]`: mapa de anotaciones recomendado para Service.

Si cambias nombres de outputs, dominios o shape de mapas, debes actualizar `stage 09` (`data.terraform_remote_state.ingress_platform` + locals).

## Anexo B — Runbook operativo (08)

### B.1 Cambio de ELB o VIP

1. `terraform apply` en `stage 08`.
2. Verificar output `ingress_private_elb_vips_by_domain`.
3. Reinstalar/actualizar ingress-nginx con anotación `kubernetes.io/elb.id` correcta.
4. Validar `curl -H "Host: whoami.dev.internal" http://<VIP>/`.
5. Reaplicar `stage 09` para que APIG tome la VIP actual.

### B.2 Rotación de host de Ingress

Si `backend_host_header` de 09 no coincide con las reglas Ingress de 08/07, APIG no encontrará backend correcto.

Pasos:

1. Actualizar host en manifiestos de Ingress (`k8s/`).
2. Aplicar `kubectl apply -k`.
3. Actualizar `backend_host_header` en `stage 09`.
4. Reaplicar `stage 09` y probar con `curl` E2E.

### B.3 Cambios de red (peering/rutas)

Síntoma típico: timeout al API server CCE o a la VIP del ELB.

Checklist:

- Ruta ida/vuelta entre subred del bastión y subred CCE/ELB.
- SG/NACL permiten puertos (`5443` para API CCE; `80/443` para ELB).
- Túneles SSH apuntan a IP/puerto vigentes.

## Anexo C — Matriz de diagnóstico rápida (08)

| Síntoma | Capa probable | Comprobación rápida | Acción |
| --- | --- | --- | --- |
| `kubectl get nodes` => `i/o timeout` | Red o túnel API | `nc -vz <IP_API> 5443` desde bastión | Corregir peering/rutas/SSH `-L` |
| Service ingress sin IP/listener | Integración ELB | `kubectl describe svc ingress-nginx-controller` | Revisar `kubernetes.io/elb.id` |
| `curl VIP` responde 404/otra app | Reglas Ingress/Host | `curl -H "Host: whoami.dev.internal" http://<VIP>/` | Ajustar host/path en Ingress |
| Burp HTML en localhost | Puerto local ocupado | `lsof -i :8080` | Usar 18080/otro puerto libre |
| Pod demo OK pero sin tráfico | Cadena Ingress | `kubectl -n demo get ingress,svc,endpoints` | Revisar service selectors y paths |

## Anexo D — Evidencia mínima para cierre de stage 08

Para considerar el stage 08 cerrado en un entorno:

1. `terraform apply` sin errores.
2. `kubectl -n ingress-nginx get pods` en `Running`.
3. Service ingress anotado con `kubernetes.io/elb.id` correcto.
4. `kubectl -n demo get ingress` muestra host esperado.
5. `curl` a VIP privada con `Host` devuelve respuesta de whoami.

Guardar en ticket/PR:

- outputs de Terraform de 08,
- `kubectl get svc ingress-nginx-controller -o yaml` (recortado),
- `curl -v` de validación.
