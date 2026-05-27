# Architecture As-Built - Huawei Cloud Platform

**Proyecto:** Acme Huawei Infrastructure  
**Entorno evaluado:** `eu-dev` (`eu-west-101`)  
**Estado del documento:** As-Built (implementado y validado)  
**Audiencia:** Arquitectura Cloud, Seguridad, Operaciones, evaluacion tecnica Huawei  
**Fecha:** YYYY-MM-DD

---

## 1. Executive Summary

Se implemento una plataforma cloud en Huawei orientada a workloads Kubernetes (CCE), con exposicion controlada hacia Internet mediante API Gateway dedicado (APIG), desacoplando el edge publico de la capa de servicios internos.

La arquitectura desplegada en `eu-dev` cumple estos objetivos:

- Separacion por capas (network, DMZ, CCE subnets, cluster, ingress, edge).
- Exposicion publica centralizada en APIG.
- Backend privado mediante ELB interno + ingress-nginx.
- Patron de enrutamiento validado de extremo a extremo con pruebas tecnicas.
- Operacion declarativa con Terraform y states por dominio funcional.

---

## 2. Scope and Boundaries

### 2.1 In Scope (as-built)

- VPC base y segmentacion de red.
- Subredes DMZ/borde y conectividad entre dominios.
- Subredes dedicadas para CCE (workers).
- Cluster CCE multi-subnet.
- Plataforma ingress sobre ELB privado.
- APIG dedicado (instancia, environment, API group, channel, API, publishment).
- Exposicion publica de API demo y validacion por VIP privada y EIP publica.

### 2.2 Out of Scope

- Aplicaciones productivas de negocio (mas alla del workload demo whoami).
- Politicas WAF avanzadas/certificados productivos gestionados.
- DR multi-region activo-activo.
- Observabilidad corporativa integral (SIEM/APM centralizado).

---

## 3. Architecture Principles

- **Layered security:** edge publico separado del plano interno.
- **Private-by-default backend:** ELB e ingress privados; APIG como punto de control.
- **Deterministic IaC:** despliegue declarativo por stages con contratos de outputs.
- **Operational traceability:** pruebas reproducibles con evidencia (curl/request-id/outputs).
- **Progressive hardening:** configuracion inicial funcional con ruta clara a endurecimiento.

---

## 4. Logical Architecture (Service View)

```text
[Internet Clients]
        |
        v
[APIG Dedicated - Public Ingress EIP]
        |
        | (VPC Channel / Private forwarding)
        v
[Private ELB - Ingress Platform]
        |
        v
[ingress-nginx in CCE]
        |
        v
[Kubernetes Services]
        |
        v
[Pods / Workloads]
```

---

## 5. Physical/Network Architecture (eu-dev)

```text
                          Huawei Cloud - eu-west-101
┌──────────────────────────────────────────────────────────────────────────────┐
│ VPC eu-prod (10.30.0.0/16)          <VPC Peering>        VPC eu-dev (10.31.0.0/16)
│ ┌─────────────────────────────┐                          ┌──────────────────────────┐
│ │ DMZ / Edge subnets          │                          │ CCE Subnets              │
│ │ ECS bastion (EIP)           │                          │ - cce-101a (10.31.5.0/24)│
│ └──────────────┬──────────────┘                          │ - cce-101b (10.31.6.0/24)│
│                │                                         └──────────────┬───────────┘
│                │                                                        │
│                │                                     ┌──────────────────v──────────────────┐
│                │                                     │ CCE Cluster (workers multi-subnet)  │
│                │                                     └──────────────────┬──────────────────┘
│                │                                                        │
│                │                                  ┌─────────────────────v──────────────────┐
│                │                                  │ Private ELB (Ingress Platform)         │
│                │                                  │ VIP privada consumida por APIG channel  │
│                │                                  └─────────────────────┬──────────────────┘
│                │                                                        │
│                │                                  ┌─────────────────────v──────────────────┐
│                └--------------------------------->│ APIG Dedicated Instance                │
│                                                   │ - VPC ingress IP (privada)             │
│                                                   │ - Ingress EIP (publica)                │
│                                                   └────────────────────────────────────────┘
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## 6. Deployed Components (As-Built)


| Layer          | Huawei Service                   | Deployment Role                              |
| -------------- | -------------------------------- | -------------------------------------------- |
| IAM/Foundation | IAM / RBAC                       | Perfiles operativos y separacion de permisos |
| Network        | VPC / Subnets / Routes / Peering | Segmentacion por dominio y conectividad      |
| Compute Access | ECS (DMZ)                        | Bastion operativo para acceso privado        |
| Kubernetes     | CCE                              | Orquestacion de workloads                    |
| Ingress        | ELB privado + ingress-nginx      | Entrada L7 interna a workloads               |
| API Edge       | APIG Dedicated                   | Publicacion y control de APIs hacia Internet |


---

## 7. APIG + CCE Integration Design

### 7.1 Data Plane

1. Cliente externo invoca `http://<APIG_EIP>/demo`.
2. APIG resuelve API publicada y environment.
3. APIG forwardea a VPC Channel cuyo member es la VIP del ELB privado.
4. ingress-nginx enruta por `Host` (`whoami.dev.internal`) al Service de destino.
5. Pod responde; APIG retorna al cliente.

### 7.2 Publish Strategy

Se despliegan dos modalidades de publicacion:

- **Environment derivado** (por ejemplo `acme_eu_dev_release`) para control explicito con `X-Stage`.
- **Native RELEASE** (si existe) para invocacion browser-friendly sin header manual.

---

## 8. Security Architecture

### 8.1 Network Controls

- Security Groups con apertura explicita de puertos de entrada necesarios.
- Backend privado (ELB interno) no expuesto directamente a Internet.
- APIG como boundary de exposicion.

### 8.2 Identity and Segregation

- Gestion RBAC en stage dedicado.
- Uso de Enterprise Project (EPS) resuelto por ID/nombre/default segun configuracion.

### 8.3 Secret Management

- AK/SK no versionados en codigo.
- Uso recomendado de `TF_VAR_`* y credenciales fuera de repositorio.

---

## 9. Availability and Resilience

- CCE desplegado sobre subredes multi-AZ (segun entorno y node pools).
- Separacion de capas permite aislar fallas (edge, ingress, workload).
- ELB + ingress controlan la distribucion interna de trafico.

Consideraciones pendientes para produccion estricta:

- Politicas de escalado automatico por capa.
- Estrategia formal DR regional.
- SLO/SLI y alertamiento corporativo.

---

## 10. Operations and Validation Evidence

Validaciones tecnicas ejecutadas y comprobadas:

- TCP reachability a VIP privada APIG.
- Respuesta APIG `200` con `X-Stage` en environment derivado.
- Respuesta APIG `200` por EIP publico tras habilitacion de inbound.
- Confirmacion de cabeceras de forwarding (`X-Forwarded-`*, `X-Original-*`) hasta workload.

Ejemplo de prueba operativa:

```bash
curl -sv --connect-timeout 5 --max-time 12 \
  -H "X-Stage: acme_eu_dev_release" \
  "http://<apig-ingress-eip>/demo"
```

---

## 11. Risks and Mitigations


| Risk                                               | Impact                     | Mitigation                                                       |
| -------------------------------------------------- | -------------------------- | ---------------------------------------------------------------- |
| Public EIP no activo o no asociado                 | API publica inaccesible    | Gestion declarativa de inbound en APIG + verificacion post-apply |
| Environment mismatch (`APIG.0101`)                 | 404 funcional              | Publicacion en env correcto + uso de `X-Stage` o RELEASE nativo  |
| Drift por cambios manuales en consola              | Inconsistencias operativas | IaC como fuente unica y controles de cambio                      |
| Dependencia de conectividad privada para operacion | Bloqueo de troubleshooting | Bastion DMZ, pruebas estandarizadas y runbooks                   |


---

## 12. Compliance and Review Notes (Huawei Evaluation Focus)

Este as-built prioriza criterios tipicamente evaluados por Huawei:

- Uso correcto de servicios gestionados Huawei (VPC, CCE, ELB, APIG).
- Segregacion de planos publico/privado.
- Trazabilidad de despliegue y operacion mediante Terraform.
- Validacion funcional de extremo a extremo con evidencia.
- Documentacion de troubleshooting y decisiones de arquitectura.

---

## 13. Roadmap (Recommended Next Steps)

1. Hardening de edge:
  - HTTPS end-to-end, certificados gestionados y politicas de seguridad API.
2. Observabilidad:
  - metricas, logs centralizados, dashboards y alertas SLO.
3. Gobernanza:
  - politicas de cambio, tagging estricto y reporte de costos por dominio.
4. Continuidad:
  - plan DR multi-region y pruebas de recuperacion.

---

## 14. Document Governance

- **Tipo:** Architecture As-Built (independiente de estructura de modulos/stages).
- **Mantenimiento:** actualizar ante cambios de topologia, servicios o controles de seguridad.
- **Versionado recomendado:** semver documental (`v1.0`, `v1.1`, etc.) + changelog.

