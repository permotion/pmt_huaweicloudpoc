# Stage 10 - WireGuard DMZ VPN

## Objetivo

Implementar acceso VPN operativo mediante **WireGuard** sobre la ECS de DMZ para:

- Acceso administrado a redes privadas (`eu-dev`, `eu-prod`) desde clientes autorizados.
- Operacion segura de `kubectl`, troubleshooting y tareas SRE sin exponer endpoints internos.
- Estandarizar un punto de entrada tecnico para operacion y soporte.

## Alcance del stage

Este stage define la instalacion y operacion de WireGuard sobre una ECS existente en DMZ.

Incluye:

- Instalacion de paquetes WireGuard en Linux (Ubuntu).
- Generacion de llaves servidor/cliente.
- Configuracion de `wg0` (server mode).
- Reglas de forwarding/NAT en el host VPN.
- Reglas de Security Group para UDP/51820.
- Validacion de conectividad VPN y acceso a destinos privados.

No incluye:

- Alta de nuevos tenants de Kubernetes (se removio del roadmap de stage 10).
- Integracion IAM corporativa avanzada (MFA/IdP) para clientes VPN.

## Dependencias

1. `03-network` aplicado (VPC/subredes/rutas base).
2. `04-dmz-subnets` aplicado (ECS de DMZ accesible por IP publica o salto corporativo).
3. `07-cce-clusters` aplicado (si se usara para acceso `kubectl` por VPN).
4. Acceso administrativo SSH a la ECS de DMZ.

## Diagrama ASCII - Topologia VPN

```text
Laptop/Operator
   (WireGuard client)
          |
          | UDP 51820 (Internet)
          v
┌──────────────────────────────────────┐
│ ECS DMZ (WireGuard Server)           │
│ - Public IP / Bastion role           │
│ - wg0: 10.200.0.1/24                 │
└──────────────┬───────────────────────┘
               |
               | routed/forwarded traffic
               v
┌──────────────────────────────────────┐
│ Private VPC networks                 │
│ - eu-dev (10.31.0.0/16)              │
│ - eu-prod (10.30.0.0/16)             │
│ - CCE API private endpoints          │
└──────────────────────────────────────┘
```

## Diseño de direccionamiento (sugerido)

- Red VPN: `10.200.0.0/24`
- Servidor VPN (`wg0`): `10.200.0.1/24`
- Clientes:
  - Operador 1: `10.200.0.10/32`
  - Operador 2: `10.200.0.11/32`

Rutas en el **cliente** (`AllowedIPs` en el `.conf`):

- Por defecto los scripts usan `**0.0.0.0/0`**: tunel completo (todo IPv4 por la DMZ; Internet sale con la IP publica de la ECS vía NAT).
- Split tunnel (solo VPCs): al crear el peer, `WG_CLIENT_ROUTES='10.31.0.0/16,10.30.0.0/16'`.

## Security baseline

### Security Group en ECS DMZ

- Inbound:
  - `udp/51820` desde CIDRs autorizados (evitar `0.0.0.0/0` en produccion).
  - `tcp/22` solo desde origenes administrativos.
- Outbound:
  - Permitido hacia redes internas objetivo.

### Host hardening minimo

- `net.ipv4.ip_forward=1`
- Reglas iptables/nft para NAT/forward.
- Persistencia de reglas tras reboot.
- Rotacion de llaves y revocacion de peers no usados.

## Scripts en el repositorio (`scripts/`)

Scripts bash para la **ECS DMZ (Ubuntu)**. Ejecutar como **root**.

### `scripts/wireguard-install.sh`

- Instala `wireguard`, `wireguard-tools`, `qrencode`.
- `net.ipv4.ip_forward=1` solo vía `/etc/sysctl.d/99-wireguard-forward.conf` (`sysctl -p` de ese fichero, sin recorrer todo el sistema).
- Crea `server.key` / `server.pub` si no existen.
- Si **no** hay `wg0.conf`: plantilla con **MASQUERADE solo para trafico `-s 10.200.0.0/24`** (pool VPN; override `WG_VPN_SUBNET`) hacia la WAN (`WG_IFACE` / interfaz por defecto).
- Opcionales: `WG_LISTEN_PORT`, `WG_SERVER_ADDRESS`, `WG_VPN_SUBNET`, `WG_IFACE`.

```bash
sudo bash wireguard-install.sh
sudo systemctl restart wg-quick@wg0
sudo wg show
```

Si `wg0.conf` **ya existia** de una version anterior del script (MASQUERADE sin `-s`), conviene **editar a mano** las lineas `PostUp`/`PostDown` para usar `-s 10.200.0.0/24` (o tu `WG_VPN_SUBNET`) antes de confiar en tunel completo; luego `systemctl restart wg-quick@wg0`.

### `scripts/wireguard-add-peer.sh`

- Genera claves y anade `[Peer]` en `wg0.conf` (marcador `# wireguard-peer: <nombre>`).
- Cliente por defecto: `**AllowedIPs = 0.0.0.0/0`** (Internet y todo IPv4 por el tunel). **DNS** en cliente: `WG_CLIENT_DNS` (default `1.1.1.1`).
- Split tunnel: `WG_CLIENT_ROUTES='10.31.0.0/16,10.30.0.0/16'`.

**Obligatorio:** `WG_ENDPOINT` = EIP publica DMZ.

```bash
sudo WG_ENDPOINT=<DMZ_EIP> bash wireguard-add-peer.sh alice 10.200.0.10/32
```

### `scripts/wireguard-remove-peer.sh`

Quita el peer de `wg0.conf` y borra `/etc/wireguard/clients/<nombre>/`. Reinicia `wg-quick@wg0`.

```bash
sudo bash wireguard-remove-peer.sh alice
```

### `scripts/wireguard-uninstall.sh`

- Sin argumentos: **para** y **deshabilita** `wg-quick@wg0`, ejecuta `wg-quick down wg0` si hay config (aplica `PostDown`).
- `--purge`: borra `/etc/wireguard` (salvo `WG_KEEP_KEYS=1`). Quita `99-wireguard-forward.conf`. Opcional: `PURGE_APT=1` junto con `--purge` para `apt remove` de paquetes.

```bash
sudo bash wireguard-uninstall.sh
sudo bash wireguard-uninstall.sh --purge
sudo PURGE_APT=1 bash wireguard-uninstall.sh --purge
```

En el portatil: importar el `.conf` en WireGuard. Con `0.0.0.0/0`, comprobar salida con `curl -4 ifconfig.me` (debe verse la **EIP de la DMZ**).

## Runbook de instalacion (manual controlado)

> Este runbook es intencionalmente operativo para una primera version.  
> Se recomienda luego automatizar con cloud-init/Ansible/Terraform provisioners controlados.

### 1) Instalar paquetes

```bash
sudo apt update
sudo apt install -y wireguard wireguard-tools qrencode
```

### 2) Crear llaves de servidor

```bash
sudo umask 077
wg genkey | sudo tee /etc/wireguard/server.key | wg pubkey | sudo tee /etc/wireguard/server.pub
```

### 3) Configurar `/etc/wireguard/wg0.conf`

```ini
[Interface]
Address = 10.200.0.1/24
ListenPort = 51820
PrivateKey = <SERVER_PRIVATE_KEY>
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -A FORWARD -o wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -D FORWARD -o wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

# Peer example
[Peer]
PublicKey = <CLIENT_PUBLIC_KEY>
AllowedIPs = 10.200.0.10/32
```

### 4) Activar forwarding

```bash
echo "net.ipv4.ip_forward=1" | sudo tee /etc/sysctl.d/99-wireguard.conf
sudo sysctl --system
```

### 5) Levantar servicio

```bash
sudo systemctl enable wg-quick@wg0
sudo systemctl restart wg-quick@wg0
sudo wg show
```

### 6) Configurar cliente (ejemplo)

```ini
[Interface]
PrivateKey = <CLIENT_PRIVATE_KEY>
Address = 10.200.0.10/32
DNS = 1.1.1.1

[Peer]
PublicKey = <SERVER_PUBLIC_KEY>
Endpoint = <DMZ_PUBLIC_IP>:51820
AllowedIPs = 10.31.0.0/16,10.30.0.0/16
PersistentKeepalive = 25
```

## Validaciones de aceptacion

1. Handshake WireGuard:

```bash
sudo wg show
```

1. Reachability privada desde cliente VPN:

```bash
ping -c 3 10.31.1.190
nc -vz 10.31.1.190 80
```

1. Caso de uso CCE/APIG privado:

```bash
curl -sv --connect-timeout 5 --max-time 12 \
  -H "X-Stage: acme_eu_dev_release" \
  "http://10.31.1.190/demo"
```

## Operacion y soporte

- Alta peer: generar llaves, asignar IP fija, agregar bloque `[Peer]`, reiniciar `wg-quick@wg0`.
- Baja peer: remover bloque + revocar configuracion cliente.
- Auditoria minima:
  - `wg show` (handshake/transfer),
  - logs `journalctl -u wg-quick@wg0`,
  - control de IPs asignadas.

## Riesgos y mitigaciones


| Riesgo                      | Impacto                        | Mitigacion                                   |
| --------------------------- | ------------------------------ | -------------------------------------------- |
| Exposicion amplia UDP/51820 | Superficie de ataque           | Restringir CIDRs de origen                   |
| Reuso de llaves             | Riesgo de acceso no autorizado | Rotacion periodica y revocacion              |
| Sin forwarding/NAT correcto | VPN conectada sin reachability | Runbook de ip_forward + iptables             |
| Drift por cambios manuales  | Inconsistencias operativas     | Documentar cambios y migrar a automatizacion |


## Entregables esperados del stage

- ECS DMZ con WireGuard activo (`wg-quick@wg0`).
- Al menos un cliente conectado con handshake valido.
- Conectividad comprobada a `eu-dev` privada.
- Evidencia de pruebas almacenada (comandos + salida).

