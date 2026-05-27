#!/usr/bin/env bash
# Instala WireGuard en Ubuntu (ECS DMZ), habilita forwarding IPv4 y crea configuracion inicial del servidor si no existe.
# NAT solo para trafico originado en la VPN (WG_VPN_SUBNET, por defecto 10.200.0.0/24) hacia la WAN.
# Ejecutar en la ECS: sudo bash wireguard-install.sh
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Ejecutar como root: sudo $0" >&2
  exit 1
fi

WG_DIR="/etc/wireguard"
LISTEN_PORT="${WG_LISTEN_PORT:-51820}"
SERVER_ADDR="${WG_SERVER_ADDRESS:-10.200.0.1/24}"
VPN_SUBNET="${WG_VPN_SUBNET:-10.200.0.0/24}"

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq wireguard wireguard-tools qrencode

sysctl_conf="/etc/sysctl.d/99-wireguard-forward.conf"
if [[ ! -f "${sysctl_conf}" ]]; then
  echo "net.ipv4.ip_forward=1" >"${sysctl_conf}"
fi
sysctl -p "${sysctl_conf}" 2>/dev/null || sysctl -w net.ipv4.ip_forward=1

mkdir -p "${WG_DIR}/clients"
chmod 700 "${WG_DIR}" || true

default_iface() {
  ip -4 route show default 0.0.0.0/0 2>/dev/null | head -1 | awk '{for (i=1;i<=NF;i++) if ($i=="dev") { print $(i+1); exit }}'
}

IFACE="$(default_iface)"
if [[ -z "${IFACE}" ]]; then
  echo "No se detecto interfaz default; define WG_IFACE (ej. eth0)." >&2
  exit 1
fi
IFACE="${WG_IFACE:-$IFACE}"

if [[ ! -f "${WG_DIR}/server.key" ]]; then
  umask 077
  wg genkey | tee "${WG_DIR}/server.key" >/dev/null
  wg pubkey <"${WG_DIR}/server.key" | tee "${WG_DIR}/server.pub" >/dev/null
fi

SERVER_PRIV="$(cat "${WG_DIR}/server.key")"

if [[ -f "${WG_DIR}/wg0.conf" ]]; then
  echo "Ya existe ${WG_DIR}/wg0.conf — no se sobrescribe. Paquetes y sysctl listos."
  echo "Para tunel completo en clientes nuevos, usar wireguard-add-peer.sh (AllowedIPs 0.0.0.0/0 por defecto)."
  exit 0
fi

umask 077
cat >"${WG_DIR}/wg0.conf" <<EOF
# Generado por wireguard-install.sh — revisar SG UDP/${LISTEN_PORT} hacia esta ECS.
[Interface]
Address = ${SERVER_ADDR}
ListenPort = ${LISTEN_PORT}
PrivateKey = ${SERVER_PRIV}
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -A FORWARD -o wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -s ${VPN_SUBNET} -o ${IFACE} -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -D FORWARD -o wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -s ${VPN_SUBNET} -o ${IFACE} -j MASQUERADE
EOF
chmod 600 "${WG_DIR}/wg0.conf"

systemctl enable wg-quick@wg0 >/dev/null 2>&1 || true
echo "Listo. Arranque: systemctl restart wg-quick@wg0 && wg show"
echo "NAT saliente: ${VPN_SUBNET} -> ${IFACE} (override WG_VPN_SUBNET / WG_IFACE)"
