#!/usr/bin/env bash
# Desinstala WireGuard en la ECS: para wg0, quita reglas PostDown y opcionalmente borra configs/paquetes.
#   sudo bash wireguard-uninstall.sh           # solo baja la interfaz y deshabilita el servicio
#   sudo bash wireguard-uninstall.sh --purge  # borra /etc/wireguard (excepto si WG_KEEP_KEYS=1) y sysctl del forward
# Con PURGE_APT=1 y --purge: apt remove wireguard qrencode (opcional).
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Ejecutar como root: sudo $0 [--purge]" >&2
  exit 1
fi

WG_DIR="/etc/wireguard"
PURGE="${1:-}"

systemctl stop wg-quick@wg0 2>/dev/null || true
systemctl disable wg-quick@wg0 2>/dev/null || true

if [[ -f "${WG_DIR}/wg0.conf" ]]; then
  wg-quick down wg0 2>/dev/null || true
fi

echo "WireGuard detenido y unidad deshabilitada."

if [[ "${PURGE}" != "--purge" ]]; then
  echo "Configs en ${WG_DIR} conservadas. Para borrarlas: sudo $0 --purge"
  exit 0
fi

if [[ "${WG_KEEP_KEYS:-0}" != "1" ]]; then
  rm -rf "${WG_DIR}"
  echo "Eliminado ${WG_DIR}"
else
  echo "WG_KEEP_KEYS=1: no se borra ${WG_DIR}"
fi

sysctl_conf="/etc/sysctl.d/99-wireguard-forward.conf"
if [[ -f "${sysctl_conf}" ]]; then
  rm -f "${sysctl_conf}"
  echo "Eliminado ${sysctl_conf} (ip_forward puede seguir en 1 hasta reinicio u otros sysctl)."
fi

if [[ "${PURGE_APT:-0}" == "1" ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get remove -y --purge wireguard wireguard-tools qrencode 2>/dev/null || apt-get remove -y wireguard wireguard-tools qrencode || true
  apt-get autoremove -y -qq || true
  echo "Paquetes wireguard/qrencode removidos (PURGE_APT=1)."
fi

echo "Purge completado."
