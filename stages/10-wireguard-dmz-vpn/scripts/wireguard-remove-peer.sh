#!/usr/bin/env bash
# Elimina un peer del servidor: quita el bloque en wg0.conf y borra /etc/wireguard/clients/<nombre>/.
# Uso: sudo bash wireguard-remove-peer.sh <nombre_peer>
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Ejecutar como root: sudo $0 <nombre_peer>" >&2
  exit 1
fi

PEER_NAME="${1:-}"
WG_DIR="/etc/wireguard"
CONF="${WG_DIR}/wg0.conf"

if [[ -z "${PEER_NAME}" ]] || [[ ! "${PEER_NAME}" =~ ^[a-zA-Z0-9][-a-zA-Z0-9_]{0,62}$ ]]; then
  echo "Uso: $0 <nombre_peer>" >&2
  exit 1
fi

if [[ ! -f "${CONF}" ]]; then
  echo "No existe ${CONF}" >&2
  exit 1
fi

if ! grep -qF "# wireguard-peer: ${PEER_NAME}" "${CONF}"; then
  echo "No hay peer '${PEER_NAME}' en ${CONF}" >&2
  exit 1
fi

tmp="$(mktemp)"
skip=0
while IFS= read -r line || [[ -n "${line}" ]]; do
  if [[ "${line}" == "# wireguard-peer: ${PEER_NAME}" ]]; then
    skip=1
    continue
  fi
  if [[ "${skip}" -eq 1 ]]; then
    if [[ "${line}" =~ ^#\ wireguard-peer: ]]; then
      skip=0
      printf '%s\n' "${line}"
    fi
    continue
  fi
  printf '%s\n' "${line}"
done <"${CONF}" >"${tmp}"
mv "${tmp}" "${CONF}"
chmod 600 "${CONF}" 2>/dev/null || true

rm -rf "${WG_DIR}/clients/${PEER_NAME}"

if systemctl is-active --quiet wg-quick@wg0 2>/dev/null; then
  systemctl restart wg-quick@wg0
else
  systemctl start wg-quick@wg0 2>/dev/null || true
fi

echo "Peer '${PEER_NAME}' eliminado. wg-quick@wg0 reiniciado si estaba activo."
