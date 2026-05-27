# Quickstart: Huawei Cloud Landing Zone (PoC)

Esta guía paso a paso te mostrará cómo desplegar la Landing Zone base y el cluster de Kubernetes (CCE) en Huawei Cloud desde cero.

## Prerrequisitos

1. **Cuenta en Huawei Cloud** con permisos de administrador.
2. **Terraform** instalado (v1.x recomendado).
3. **kubectl** instalado (para interactuar con el cluster).
4. **Credenciales AK/SK** de Huawei Cloud exportadas en tu terminal:

   ```bash
   export TF_VAR_huaweicloud_access_key="<TU_ACCESS_KEY>"
   export TF_VAR_huaweicloud_secret_key="<TU_SECRET_KEY>"
   ```

## Paso 0: Preparar el Backend de Terraform

Esta arquitectura utiliza un **estado distribuido** (un state separado por cada stage) almacenado en un bucket compatible con S3 (OBS de Huawei Cloud).

1. Crea un bucket OBS en tu cuenta (por ejemplo, `acme-terraform-state`).
2. Actualiza el nombre del bucket en todos los archivos `backend*.hcl` de los diferentes stages, reemplazando `<YOUR_OBS_BUCKET>` por tu bucket real.

*Nota: Para mantener la compatibilidad con el backend `s3` de Terraform en Huawei Cloud OBS, asegúrate de tener configurado tu `~/.aws/credentials` con las mismas claves AK/SK bajo el perfil `[huawei]`.*

## Paso 0.5: Preparar las Claves SSH (Key Pairs)

Antes de lanzar las máquinas virtuales o los nodos de Kubernetes, necesitas crear un **Key Pair** en la consola de Huawei Cloud.

1. Ve a la consola de Huawei Cloud (Compute > Elastic Cloud Server > Key Pair).
2. Crea un Key Pair llamado `REPLACE_ME` (o usa tu propio nombre y actualiza los archivos `terraform.tfvars`).
3. Descarga el archivo `.pem` y guárdalo de forma segura en tu máquina local.

## Paso 1: IAM y RBAC Base (Stage 02)

*(El Stage 01 es una guía conceptual, comenzamos la ejecución en el 02)*.

```bash
cd stages/02-rbac
terraform init -reconfigure -backend-config=backend.hcl
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
cd ../..
```

## Paso 2: Red Base - VPCs y Peering (Stage 03)

Despliega las VPCs principales para tus entornos (ej. `eu-dev`, `eu-prod`).

```bash
cd stages/03-network
terraform init -reconfigure -backend-config=backend.hcl
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
cd ../..
```

## Paso 3: Subredes DMZ (Stage 04)

```bash
cd stages/04-dmz-subnets
terraform init -reconfigure -backend-config=backend.hcl
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
cd ../..
```

## Paso 4: Subredes para Nodos Kubernetes (Stage 06)

*Nota: Utilizamos un backend distinto para `eu-dev` para aislar los entornos.*

```bash
cd stages/06-cce-subnets
terraform init -reconfigure -backend-config=backend-eu-dev.hcl
terraform plan -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars
cd ../..
```

## Paso 5: Cluster Kubernetes CCE (Stage 07)

Este paso levantará el Control Plane de CCE y los Node Pools en las subredes creadas en el stage 06.

```bash
cd stages/07-cce-clusters
terraform init -reconfigure -backend-config=backend-eu-dev.hcl
terraform plan -var-file=eu-dev.tfvars
terraform apply -var-file=eu-dev.tfvars
cd ../..
```

## Siguientes Pasos

¡Felicidades! Tienes tu infraestructura base y tu cluster de Kubernetes funcionando. 

Para continuar con la publicación de servicios web, consulta los READMEs de:
- **[Stage 08 - Ingress Platform](stages/08-ingress-platform/README.md):** Para desplegar Ingress Nginx respaldado por un ELB privado.
- **[Stage 09 - API Gateway Edge](stages/09-apigateway-edge/README.md):** Para publicar de forma segura tus APIs hacia Internet usando Huawei Cloud API Gateway.
