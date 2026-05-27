# 08 Ingress Platform - Kubernetes Manifests

Artefactos declarativos para validar ingress interno en `eu-dev` y dejar trazabilidad.

Para **túneles SSH** (API de Kubernetes y VIP del ELB), **ajuste de kubeconfig** y **pruebas end-to-end**, véase el README principal del stage: [../README.md](../README.md).

## Archivos

- `demo-namespace.yaml`: namespace `demo`.
- `demo-whoami.yaml`: deployment + service + ingress de prueba.
- `kustomization.yaml`: agrupa los recursos demo.
- `ingress-nginx-service-patch.json`: patch merge para anotar `kubernetes.io/elb.id`.

## Uso rapido

1) Aplicar demo app:

```bash
kubectl apply -k stages/08-ingress-platform/k8s
kubectl -n demo get pods,svc,ingress -o wide
```

2) Enlazar ingress-nginx al ELB creado por Terraform:

```bash
# Reemplazar REPLACE_ME_ELB_ID por el output de Terraform.
sed 's/REPLACE_ME_ELB_ID/3f232175-3f8e-4824-8b28-1bacaab59475/' \
  stages/08-ingress-platform/k8s/ingress-nginx-service-patch.json \
  | kubectl -n ingress-nginx patch svc ingress-nginx-controller --type merge --patch-file /dev/stdin
```

3) Validar servicio de ingress:

```bash
kubectl -n ingress-nginx get svc ingress-nginx-controller -o wide
kubectl -n ingress-nginx get events --sort-by=.lastTimestamp
```

4) Prueba funcional:

```bash
curl -H "Host: whoami.dev.internal" http://<VIP_ELB_PRIVADA>/
```
