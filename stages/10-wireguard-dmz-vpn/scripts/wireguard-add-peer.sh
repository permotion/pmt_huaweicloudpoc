#!/usr/bin/env bash
# Alta de peer WireGuard: claves, [Peer] en servidor y .conf para el portatil.
# Por defecto tunel completo (AllowedIPs = 0.0.0.0/0): todo IPv4 sale por la DMZ (NAT en servidor).
# Uso:   sudo WG_ENDPOINT=<EIP_DMZ> bash wireguard-add-peer.sh <nombre> <ip_vpn/32>
# Split tunnel (solo VPCs): WG_CLIENT_ROUTES='10.31.0.0/16,10.30.0.0/16'
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Ejecutar como root: sudo $0 ..." >&2
  exit 1
fi

PEER_NAME="${1:-}"
PEER_ADDR="${2:-}"
# Tunel completo por defecto (Internet + redes privadas alcanzables vía NAT en la ECS).
CLIENT_ROUTES="${WG_CLIENT_ROUTES:-0.0.0.0/0}"
CLIENT_DNS="${WG_CLIENT_DNS:-1.1.1.1}"
WG_DIR="/etc/wireguard"
ENDPOINT="${WG_ENDPOINT:-}"

usage() {
  echo "Uso: WG_ENDPOINT=<EIP_publica_DMZ> $0 <nombre_peer> <direccion_vpn_ej_10.200.0.10/32>" >&2
  echo "Por defecto AllowedIPs del cliente = 0.0.0.0/0 (tunel completo / salida Internet por la DMZ)." >&2
  echo "Split tunnel: WG_CLIENT_ROUTES='10.31.0.0/16,10.30.0.0/16'" >&2
  echo "DNS en cliente: WG_CLIENT_DNS (default ${CLIENT_DNS})" >&2
  exit 1
}

[[ -n "${PEER_NAME}" && -n "${PEER_ADDR}" ]] || usage
[[ "${PEER_NAME}" =~ ^[a-zA-Z0-9][-a-zA-Z0-9_]{0,62}$ ]] || {
  echo "nombre_peer invalido (alfanumerico, -, _)" >&2
  exit 1
}
[[ -n "${ENDPOINT}" ]] || {
  echo "Definir WG_ENDPOINT con la EIP publica del servidor WireGuard (DMZ)." >&2
  exit 1
}

if [[ ! -f "${WG_DIR}/wg0.conf" ]] || [[ ! -f "${WG_DIR}/server.pub" ]]; then
  echo "Falta ${WG_DIR}/wg0.conf o server.pub. Ejecutar primero wireguard-install.sh" >&2
  exit 1
fi

if grep -qF "# wireguard-peer: ${PEER_NAME}" "${WG_DIR}/wg0.conf"; then
  echo "El peer '${PEER_NAME}' ya existe en wg0.conf" >&2
  exit 1
fi

CLIENT_DIR="${WG_DIR}/clients/${PEER_NAME}"
mkdir -p "${CLIENT_DIR}"
umask 077
wg genkey | tee "${CLIENT_DIR}/private.key" >/dev/null
wg pubkey <"${CLIENT_DIR}/private.key" | tee "${CLIENT_DIR}/public.key" >/dev/null
CLIENT_PRIV="$(cat "${CLIENT_DIR}/private.key")"
CLIENT_PUB="$(cat "${CLIENT_DIR}/public.key")"
SERVER_PUB="$(cat "${WG_DIR}/server.pub")"
LISTEN_PORT="${WG_LISTEN_PORT:-51820}"

{
  echo ""
  echo "# wireguard-peer: ${PEER_NAME}"
  echo "[Peer]"
  echo "PublicKey = ${CLIENT_PUB}"
  echo "AllowedIPs = ${PEER_ADDR}"
} >>"${WG_DIR}/wg0.conf"

CLIENT_CONF="${CLIENT_DIR}/${PEER_NAME}.conf"
umask 077
cat >"${CLIENT_CONF}" <<EOF
# Tunel cliente: AllowedIPs = ${CLIENT_ROUTES} (0.0.0.0/0 = salida Internet vía servidor)
[Interface]
PrivateKey = ${CLIENT_PRIV}
Address = ${PEER_ADDR}
DNS = ${CLIENT_DNS}

[Peer]
PublicKey = ${SERVER_PUB}
Endpoint = ${ENDPOINT}:${LISTEN_PORT}
AllowedIPs = ${CLIENT_ROUTES}
PersistentKeepalive = 25
EOF
chmod 600 "${CLIENT_CONF}"

if systemctl is-active --quiet wg-quick@wg0 2>/dev/null; then
  systemctl restart wg-quick@wg0
else
  systemctl start wg-quick@wg0 2>/dev/null || echo "Iniciar manualmente: systemctl start wg-quick@wg0" >&2
fi

echo "--- Cliente: ${CLIENT_CONF} (AllowedIPs=${CLIENT_ROUTES})"
echo "--- Copiar al portatil como ${PEER_NAME}.conf:"
echo "----------------------------------------"
cat "${CLIENT_CONF}"
echo "----------------------------------------"
if command -v qrencode >/dev/null 2>&1; then
  echo "--- QR:"
  qrencode -t ansiutf8 <"${CLIENT_CONF}"
fi
