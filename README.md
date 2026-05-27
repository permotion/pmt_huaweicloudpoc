# Huawei Cloud Landing Zone (PoC / Reference Architecture)

Este repositorio es una Prueba de Concepto (PoC) y Arquitectura de Referencia que demuestra cómo construir una **Landing Zone rápida y modular en Huawei Cloud** utilizando Terraform.

El proyecto está diseñado para ser desplegado por etapas (stages), lo que permite:
- **Blast Radius reducido:** Cada stage mantiene su **estado independiente** en OBS (backend `s3` compatible). Un error en un stage no corrompe la infraestructura de los demás.
- **Modularidad:** Puedes elegir desplegar solo la red, o llegar hasta Kubernetes (CCE) y API Gateway.
- **Aprendizaje guiado:** Ideal para entender cómo interactúan los componentes de red, seguridad y contenedores en Huawei Cloud.

> 🚀 **¿Quieres empezar rápido?**  
> Ve directamente a la guía paso a paso en el **[QUICKSTART](QUICKSTART.md)**.

## Arquitectura objetivo (alto nivel)

El objetivo final de esta PoC es exponer de forma segura aplicaciones alojadas en Kubernetes hacia Internet, utilizando un API Gateway como punto de entrada único:

```text
Internet
  -> API Gateway dedicado (stage 09)
  -> ELB privado de ingress (stage 08)
  -> ingress-nginx controller (stage 08, in-cluster)
  -> Services / Pods (stage 07)
```

## Diagrama ASCII - Networking (03/04/06/07)

```text
                           Huawei Cloud (eu-west-101)
┌─────────────────────────────────────────────────────────────────────────────┐
│ VPC eu-prod (10.30.0.0/16)                          VPC eu-dev (10.31.0.0/16)
│ ┌──────────────────────────────┐   VPC Peering      ┌──────────────────────┐ │
│ │ DMZ / edge subnets (04)      │<------------------>| DMZ / edge subnets   │ │
│ │ - ECS bastion (EIP)          │                    │ (si aplica)          │ │
│ └──────────────────────────────┘                    └──────────────────────┘ │
│                                                                    │          │
│                                                                    │ routes   │
│                                                                    v          │
│                                                     ┌────────────────────────┐ │
│                                                     │ CCE subnets (06)       │ │
│                                                     │ - cce-101a 10.31.5.0/24│ │
│                                                     │ - cce-101b 10.31.6.0/24│ │
│                                                     └───────────┬────────────┘ │
│                                                                 │              │
│                                                                 v              │
│                                                     ┌────────────────────────┐ │
│                                                     │ CCE cluster (07)       │ │
│                                                     │ node pools multi-AZ    │ │
│                                                     └────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Diagrama ASCII - APIG + CCE (08/09)

```text
Client (Internet)
      |
      v
┌───────────────────────────────────────────────┐
│ APIG Dedicated Instance (09)                  │
│ - Ingress EIP (public inbound)                │
│ - VPC ingress IP (private)                    │
│ - API /demo published                         │
│ - Env custom (X-Stage) + native RELEASE       │
└───────────────────────┬───────────────────────┘
                        |
                        | VPC Channel (member = private ELB VIP)
                        v
┌───────────────────────────────────────────────┐
│ Private ELB for ingress (08)                 │
│ VIP: ingress_private_elb_vips_by_domain       │
└───────────────────────┬───────────────────────┘
                        |
                        v
┌───────────────────────────────────────────────┐
│ ingress-nginx controller (08, in cluster)     │
│ Host routing (whoami.dev.internal)            │
└───────────────────────┬───────────────────────┘
                        |
                        v
┌───────────────────────────────────────────────┐
│ Services / Pods (07)                          │
│ demo whoami                                   │
└───────────────────────────────────────────────┘
```

## Índice por stages

Cada carpeta en `stages/` contiene su propio `README.md` con dependencias, variables, ejecución y troubleshooting.

| Stage | Contenido |
| --- | --- |
| `01-foundation` | [README](stages/01-foundation/README.md) - bootstrap Terraform / OBS |
| `02-rbac` | [README](stages/02-rbac/README.md) - IAM, grupos y permisos |
| `03-network` | [README](stages/03-network/README.md) - VPC base, subred principal, peering/rutas |
| `04-dmz-subnets` | [README](stages/04-dmz-subnets/README.md) - DMZ, subredes borde, NAT opcional |
| `05-ecs-workloads` | [README](stages/05-ecs-workloads/README.md) - demo ECS/ELB (opcional) |
| `06-cce-subnets` | [README](stages/06-cce-subnets/README.md) - subredes workers CCE + NAT CCE |
| `07-cce-clusters` | [README](stages/07-cce-clusters/README.md) - clusters CCE, node pools, runbooks |
| `08-ingress-platform` | [README](stages/08-ingress-platform/README.md) - ELB privado + ingress controller + pruebas |
| `09-apigateway-edge` | [README](stages/09-apigateway-edge/README.md) - APIG dedicado, publicación API, EIP inbound |
| `10-wireguard-dmz-vpn` | [README](stages/10-wireguard-dmz-vpn/README.md) - WireGuard VPN sobre ECS DMZ |
| `11-rds-poc` | [README](stages/11-rds-poc/README.md) - RDS MySQL PoC (subred principal 03, SG, EPS) |

## Siguientes pasos para Producción (Future Enhancements)

Al ser una Prueba de Concepto pensada para levantar un entorno de forma rápida, se han tomado ciertas simplificaciones. Si deseas llevar esta arquitectura a un entorno de **Producción real**, recomendamos implementar las siguientes mejoras arquitectónicas:

1. **Separación de roles: VPN vs Bastion SSH**
   Actualmente, el Stage 10 despliega el túnel WireGuard sobre la misma máquina virtual de la DMZ que se usa como Bastion SSH. En producción, esto es un punto único de fallo. Se recomienda separar estos roles en instancias diferentes o depender exclusivamente de una VPN empresarial (eliminando el acceso SSH directo al Bastion).

2. **Seguridad de red: Security Groups estrictos**
   El código actual delega gran parte del filtrado a los grupos de seguridad por defecto de Huawei Cloud. En un entorno productivo bajo el modelo "Zero Trust", deberías crear un Stage adicional dedicado exclusivamente a aprovisionar Security Groups con reglas estrictas (por ejemplo: los Nodos de CCE *solo* aceptan tráfico del ELB privado; el ELB privado *solo* acepta tráfico de la IP interna del API Gateway).

3. **Optimización de Egress: Consolidación de NAT Gateways**
   Por diseño modular de la PoC, es posible aprovisionar un NAT Gateway en la DMZ (Stage 04) y *otro* NAT Gateway distinto para el cluster CCE (Stage 06). Esto duplica costos y puede generar conflictos con la ruta por defecto (`0.0.0.0/0`). Para producción, consolida el tráfico de salida en un único NAT Gateway centralizado a nivel de VPC.

## Seguridad y Secretos

- **Nunca** incluyas credenciales AK/SK estáticas en los archivos `.tfvars`. 
- Utiliza siempre variables de entorno exportadas en tu terminal o inyectadas por tu sistema de CI/CD:
  ```bash
  export TF_VAR_huaweicloud_access_key="..."
  export TF_VAR_huaweicloud_secret_key="..."
  ```

## Estructura del repositorio

```text
huawei-infrastructure/
  README.md
  QUICKSTART.md
  stages/
    01-foundation/
    02-rbac/
    03-network/
    ...
    11-rds-poc/
  modules/
    network/
    dmz-subnets/
    cce-subnets/
    cce/
    ecs-dmz-multiport/
    ecs-http-behind-elb/
    namespaces/
    iam/
```
