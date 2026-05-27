# Stage 09 — API Gateway Edge

## Objetivo

Exponer APIs hacia Internet mediante una **instancia dedicada de API Gateway (APIG)** en Huawei Cloud, con backend HTTP hacia la **VIP privada del ELB de ingress** creado en el stage **08**.

Patrón de tráfico:

```text
Internet → APIG (EIP) → (VPC) → ELB privado (08) → Ingress/nginx → Services/Pods (07)
```

Este stage declara en Terraform:

- Security group para la instancia APIG.
- `huaweicloud_apig_instance` (edición configurable, por defecto **BASIC**).
- `huaweicloud_apig_channel` con miembro **IP** = VIP del ELB privado (stage **08**): el proveedor **no** permite usar `web.backend_address` y `web.host_header` a la vez en `huaweicloud_apig_api`; el canal VPC cubre la VIP y la API fija el `Host` para el Ingress.
- Entorno (nombre efectivo tipo `acme_eu_dev_release`), un grupo de APIs opcional (`acme-edge-…`) para organización, y una API HTTP de **demo** en el grupo **DEFAULT** del gateway (`GET /demo` por defecto) — obligatorio para invocación por IP según Huawei — publicada contra ese canal con `**Host`** = `backend_host_header` (Ingress `whoami` del stage 08). Además, la demo se publica también en el entorno nativo **RELEASE** (si existe) para permitir prueba directa desde navegador sin `X-Stage`.

## Dependencias


| Stage                   | Requisito                                                                                               |
| ----------------------- | ------------------------------------------------------------------------------------------------------- |
| **03-network**          | Outputs `network_vpc_ids` y `network_subnet_ids` para `apig_network_domain`.                            |
| **07-cce-clusters**     | Cluster operativo (pods Ready).                                                                         |
| **08-ingress-platform** | Outputs `ingress_private_elb_vips_by_domain` para `ingress_domain`; ingress controller enlazado al ELB. |


### Red y seguridad

- La instancia APIG se despliega en **VPC/subred** indicadas por **03** (`apig_network_domain`). Debe existir **enrutamiento** desde esa subred hacia la VIP del ELB privado (típicamente misma VPC `eu-dev` o rutas ya definidas entre subredes).
- El security group creado aquí permite **entrada** `tcp/80` y `tcp/443` desde `0.0.0.0/0` y **salida** IPv4 amplia para alcanzar el backend privado. Ajusta en producción (CIDRs, WAF, etc.).

## Archivos


| Archivo              | Uso                                                  |
| -------------------- | ---------------------------------------------------- |
| `backend-eu-dev.hcl` | Backend OBS para state `apigateway-edge/eu/dev/...`. |
| `eu-dev.tfvars`      | Ejemplo `eu-dev` (sin credenciales).                 |
| `main.tf`            | Recursos APIG + SG + API demo + publicación.         |
| `data.tf`            | Remote state **03** + **08**.                        |
| `locals.tf`          | VIP del ELB, subnet del APIG, AZs.                   |


## Credenciales

No commitees AK/SK. Usa:

```bash
export TF_VAR_huaweicloud_access_key="..."
export TF_VAR_huaweicloud_secret_key="..."
```

Backend OBS: perfil `huawei` en `backend-eu-dev.hcl` (como otros stages).

### Cuentas EPS (Enterprise Project Service)

Si el `apply` falla con `**APIC.7241**` (`enterprise project id can not be null for eps user`), hace falta un **Enterprise Project ID** válido en las llamadas a APIG.

#### Dónde ver el UUID en consola

Ruta típica: **Management & Governance** → **Enterprise Management** → **Enterprise Projects** (o **Enterprise Project Management** según idioma/región). Ahí ves **nombre** y **ID** (UUID) de cada proyecto empresarial.

**No** es lo mismo que el **project_id** de IAM que aparece en muchas URLs de API REST (`/v2/<hex>/...`): ese suele ser el proyecto de la cuenta en la región; el **Enterprise Project** es el recurso EPS con su propio UUID.

#### Sacarlo por API (oficial Huawei)

El servicio EPS expone listado de proyectos empresariales (por ejemplo API **ListEnterpriseProjects** / `GET` sobre el endpoint EPS de tu región). El proveedor Terraform usa esa misma familia de APIs internamente.

En Terraform puedes listar proyectos con:

- `**data.huaweicloud_enterprise_projects`** — lista filtrable (`name`, `enterprise_project_id`, etc.).
- `**data.huaweicloud_enterprise_project**` — un proyecto por `**name**` o por `**id**` (el valor `**0**` significa *default enterprise project* en documentación Huawei).

Este stage resuelve el ID así (orden de prioridad):

1. `**enterprise_project_id*`* si informas un UUID (no vacío y distinto de `"0"`).
2. Si pones `**enterprise_project_id = "0"**`, se usa el proyecto por defecto resuelto por la API vía data source `id = "0"`.
3. Si `**enterprise_project_id**` está vacío y `**enterprise_project_name**` tiene valor, se llama al data source por **nombre** (misma API de listado EPS).
4. Si ambos están vacíos/`null`, se usa el **proyecto empresarial por defecto** (`data.huaweicloud_enterprise_project` con `id = "0"`).

Tras un `apply`, revisa el output `**enterprise_project_id_resolved`** para ver qué UUID se aplicó al APIG.

#### Variables

```hcl
# Opción explícita
enterprise_project_id = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# O solo nombre (búsqueda EPS; debe coincidir con la consola)
enterprise_project_name = "MiProyecto"

# O dejar ambos en blanco/null para usar el default EPS (API id "0")
enterprise_project_id   = ""
enterprise_project_name = null
```

## Ejecución (eu-dev)

```bash
cd stages/09-apigateway-edge

terraform init -reconfigure -backend-config=backend-eu-dev.hcl
terraform plan  -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars

terraform output apig_ingress_public_address
terraform output apig_backend_target
terraform output apig_demo_invoke_hint
```

## Prueba end-to-end

1. Espera a que el output `apig_ingress_public_address` (EIP) esté asignado y la API publicada (recurso `huaweicloud_apig_api_publishment`).
2. Desde Internet (o `curl` local), invoca la ruta publicada. Huawei suele exponer la API bajo el EIP y el path definido (`/demo` por defecto); si la consola APIG muestra un prefijo adicional (grupo/entorno), úsalo tal cual indique la UI.
3. La demo está en el grupo **DEFAULT** (necesario para invocación por IP). El entorno publicado principal lleva nombre **derivado** (output `apig_environment_name`), por lo que sin cabecera APIG puede responder **APIG.0101**; usa `X-Stage` con ese nombre:

```bash
curl -sS -H "X-Stage: <apig_environment_name>" "http://<VPC_INGRESS_IP_APIG>/demo"
```

   Alternativas sin `X-Stage`:

- URL browser-friendly del output `**apig_demo_browser_url**` (cuando existe EIP de entrada).
- Dominio del grupo (`**default_group_sl_domain**` en output `apig_demo_invoke_hint`), sujeto a límites de depuración de Huawei.

La petición debe llegar al backend `http://<VIP_ELB>:80` con cabecera `Host: whoami.dev.internal` (valor por defecto en `eu-dev.tfvars`), coincidiendo con el manifiesto demo del **08**.

### ms-core (stage 13) — no queda igual si se crea a mano en consola

Si creás la API solo en la UI, suele quedar **distinto** a `acme-demo-whoami-http`:

| Campo | whoami (correcto para EIP) | API manual típica (incorrecta) |
| --- | --- | --- |
| API group | **DEFAULT** | `acme-edge-eu-dev` (grupo custom) |
| Security | **None** | **App** (exige AppKey) |
| Environment | `RELEASE` **y** `acme_eu_dev_release` | solo `acme_eu_dev_release` |
| Backend | Canal VPC + `Host: whoami.dev.internal` | a veces mal configurado |

**Recomendación:** borrar o despublicar la API manual (`API_2lrm` en grupo `acme-edge-eu-dev`) y aplicar Terraform con `enable_ms_core_api = true` (recurso `huaweicloud_apig_api.ms_core_http`).

Prueba ms-core tras `terraform apply`:

```bash
terraform output apig_ms_core_browser_url
# o
curl -sS -H "X-Stage: $(terraform output -raw apig_environment_name)" \
  "http://$(terraform output -raw apig_ingress_public_address)/v3/ms-core/actuator/health"
```

### HTTPS

Si solo expones HTTPS en el cliente, prueba `https://<EIP>/...` y revisa certificado (en PoC puede hacer falta dominio y certificado gestionado en APIG).

## Variables destacadas


| Variable                                                               | Descripción                                                                                                                                   |
| ---------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| `apig_network_domain`                                                  | Clave en outputs del **03** donde están VPC/subred del APIG (p. ej. `eu-dev`).                                                                |
| `ingress_domain`                                                       | Clave en outputs del **08** para la VIP (`ingress_private_elb_vips_by_domain`).                                                               |
| `backend_host_header`                                                  | Valor del header `Host` hacia el ELB; debe coincidir con el `Ingress` de **whoami**.                                                            |
| `backend_demo_path`                                                    | Path público en APIG (default `/demo`).                                                                                                       |
| `enable_ms_core_api`                                                   | Crea API `acme-ms-core-http` en grupo **DEFAULT**, auth **NONE**, publicada como whoami (optional).                                              |
| `ms_core_public_path` / `ms_core_backend_web_path`                     | Prefijo público y path al ELB (default `/v3/ms-core`).                                                                                         |
| `ms_core_backend_host_header`                                          | Debe ser `ms-core.dev.internal` (Ingress of your custom app).                                                                                       |
| `apig_edition`                                                         | **BASIC** (barato, PoC) vs ediciones superiores.                                                                                              |
| `apig_subnet_id`                                                       | Opcional; fuerza subnet si no quieres la principal del **03**.                                                                                |
| `apig_ingress_bandwidth_size` + `apig_ingress_bandwidth_charging_mode` | Activa/desactiva desde Terraform el **Inbound Access EIP** del gateway dedicado.                                                              |
| `apig_environment_name`                                                | Sufijo del nombre del entorno en la nube (el nombre completo se deriva con `org` y `apig_network_domain`; ver troubleshooting **APIG.3205**). |


## Coste y límites

- Las instancias **dedicadas APIG** tienen coste por edición y ancho de banda; **BASIC** suele servir para PoC con tráfico bajo.
- Hay límites de número de gateways por proyecto (véase documentación Huawei).

## Troubleshooting

### `APIC.7211` — `parameter name[remark]`

La API suele mapear `**description`** a `remark`. Huawei **no permite** los caracteres `<` y `>` en la descripción; evita también la flecha `**->`** (contiene `>`). Usa texto plano sin esos símbolos.

### `APIC.7241` — EPS / `enterprise project id`

Ver [Cuentas EPS](#cuentas-eps-enterprise-project-service).

### `APIG.3205` — The environment name already exists

En instancias dedicadas suele existir ya un entorno llamado `**release**`. Este stage construye un nombre único (`{org}_{apig_network_domain}_{apig_environment_name}`, guiones sustituidos por `_`). Si aun así choca (por ejemplo recreación manual en consola), cambia `apig_environment_name` en tfvars o **importa** el entorno existente al recurso `huaweicloud_apig_environment.release` con `terraform import ... <instance_id>/<environment_id>`.

### `APIG.0101` — The API does not exist or has not been published (llamando por IP)

En gateway **dedicado**, la documentación Huawei indica que las llamadas usando la **IP del gateway** (VIP VPC o EIP) solo enrutan APIs del grupo **DEFAULT** que crea la plataforma. Las APIs en grupos personalizados suelen invocarse por el **subdominio de depuración** (`sl_domain`) del grupo o por dominio asociado. Este stage coloca la API demo en el grupo DEFAULT (resuelto vía `data.huaweicloud_apig_groups`) para que `http://<vpc_ingress_address>/…` funcione. Si la publicación es en un entorno con nombre no estándar, puede hacer falta la cabecera `**X-Stage: <nombre_entorno>`** (ver output `apig_environment_name`).

## Siguiente stage

**10-wireguard-dmz-vpn**: acceso VPN operativo (WireGuard) sobre ECS DMZ para operar red privada y endpoints internos.

## Anexo A — Comportamiento real validado (eu-dev)

Durante la validación end-to-end en `eu-dev` quedaron confirmados estos puntos:

1. El gateway dedicado responde por VIP privada (`apig_vpc_ingress_address`).
2. Si la API está publicada en entorno derivado (por ejemplo `acme_eu_dev_release`), la invocación por IP requiere `X-Stage`.
3. La invocación por EIP público funciona cuando el inbound público está realmente habilitado y asociado.
4. Publicar también en entorno nativo `RELEASE` permite prueba directa en navegador (sin header manual).

## Anexo B — Runbook operativo (09)

### B.1 Alta inicial

1. `terraform apply -var-file=eu-dev.tfvars`
2. Verificar:
  - `apig_instance_id`
  - `apig_vpc_ingress_address`
  - `apig_demo_api_id`
  - `apig_environment_name`
3. Probar privado:

```bash
curl -sS -H "X-Stage: $(terraform output -raw apig_environment_name)" \
  "http://$(terraform output -raw apig_vpc_ingress_address)$(terraform output -json apig_demo_invoke_hint | jq -r .path)"
```

### B.2 Habilitar/operar inbound público desde Terraform

Para activar EIP inbound en gateway dedicado:

```hcl
apig_ingress_bandwidth_size          = 5
apig_ingress_bandwidth_charging_mode = "bandwidth"
```

Luego:

```bash
terraform apply -var-file=eu-dev.tfvars
terraform output apig_demo_invoke_hint
```

Usa `apig_demo_invoke_hint.ingress_eip` como IP de prueba pública.

### B.3 Prueba navegador sin header

Usar output:

```bash
terraform output apig_demo_browser_url
```

Este output depende de que exista entorno nativo `RELEASE` y de que la API esté publicada ahí (recurso `huaweicloud_apig_api_publishment.demo_http_native_release`).

## Anexo C — Matriz de validación (privado/publico/browser)


| Escenario           | Comando                                      | Resultado esperado                   |
| ------------------- | -------------------------------------------- | ------------------------------------ |
| Privado sin stage   | `curl http://<VIP>/demo`                     | `APIG.0101` en entornos no `RELEASE` |
| Privado con stage   | `curl -H "X-Stage: <env>" http://<VIP>/demo` | `200`                                |
| Público con stage   | `curl -H "X-Stage: <env>" http://<EIP>/demo` | `200`                                |
| Browser URL directa | abrir `apig_demo_browser_url`                | `200` sin header manual              |
| Dominio debug group | `curl http://<sl_domain>/demo`               | sujeto a límites Huawei              |


## Anexo D — Diagnóstico por síntomas (09)

### `APIG.0101`

Causas frecuentes:

- API no publicada en ese entorno.
- Invocación por IP sin `X-Stage` cuando el entorno efectivo no es `RELEASE`.
- API en grupo no enrutable por el modo de acceso (por eso se usa grupo DEFAULT para demo por IP).

### `apig_ingress_public_address = ""`

Interpretación:

- Inbound EIP no habilitado/estable aún, o lectura inconsistente del provider.
- Revisar `apig_demo_invoke_hint.ingress_eip`; suele reflejar antes la IP real en algunas corridas.

Acción:

1. confirmar vars `apig_ingress_bandwidth_*`,
2. reaplicar,
3. probar conectividad TCP (`nc -vz <EIP> 80`).

### Timeout a EIP pero VIP privada responde

La capa APIG/backend está sana; el problema está en:

- inbound público no activo,
- EIP no asociado al gateway esperado,
- o filtrado/ruta de red externa.

### Funciona por curl y falla en browser

Si browser recibe `APIG.0101`, casi siempre faltan headers (`X-Stage`). Solución: usar `apig_demo_browser_url` (publicación en `RELEASE`) o cliente que permita headers.

## Anexo E — Contrato de salida para stages siguientes

Para consumidores de stage 09 (operación, QA, stage 10):

- `apig_instance_id`: referencia estable del gateway.
- `apig_vpc_ingress_address`: endpoint interno.
- `apig_demo_invoke_hint`: datos operativos (EIP, path, env, sl_domain).
- `apig_environment_name`: valor oficial para header `X-Stage`.
- `apig_demo_browser_url`: URL sin header cuando release nativo está disponible.

## Anexo F — Checklist de cierre de stage 09

1. `terraform apply` limpio.
2. `curl` privado con `X-Stage` => `200`.
3. `curl` público con `X-Stage` => `200`.
4. Navegador en `apig_demo_browser_url` => `200` (si aplica).
5. Evidencia guardada (outputs + curls + request IDs).

