#!/usr/bin/env bash
# =============================================================================
# Generador de CA Local y Certificados SSL/TLS (SAN) - Biblio-TK
# Uso:
#   ./scripts/generate-ssl-certs.sh [DOMINIO] [IP_LAN] [--force]
#   SSL_DOMAIN=bibliotk.utt.local SSL_LAN_IP=192.168.1.50 ./scripts/generate-ssl-certs.sh
#
# Genera:
#   - nginx/certs/bibliotk-local-ca.crt  (CA para instalar en clientes/Rocky Linux)
#   - nginx/certs/fullchain.pem          (Certificado servidor + CA local)
#   - nginx/certs/privkey.pem            (Llave privada con permisos 600)
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CERTS_DIR="${SSL_CERTS_DIR:-${REPO_ROOT}/nginx/certs}"

FORCE=0
POSITIONAL=()
for arg in "$@"; do
  case "$arg" in
    --force|-f)
      FORCE=1
      ;;
    --help|-h)
      echo "Uso: $0 [DOMINIO] [IP_LAN] [--force]"
      exit 0
      ;;
    *)
      POSITIONAL+=("$arg")
      ;;
  esac
done

DOMAIN="${POSITIONAL[0]:-${SSL_DOMAIN:-bibliotk.local}}"
LAN_IP="${POSITIONAL[1]:-${SSL_LAN_IP:-}}"

if ! command -v openssl >/dev/null 2>&1; then
  echo "Error: 'openssl' no está instalado en el sistema." >&2
  exit 1
fi

mkdir -p "${CERTS_DIR}"

CA_KEY="${CERTS_DIR}/bibliotk-local-ca.key"
CA_CRT="${CERTS_DIR}/bibliotk-local-ca.crt"
CA_SRL="${CERTS_DIR}/bibliotk-local-ca.srl"
SRV_KEY="${CERTS_DIR}/privkey.pem"
SRV_CSR="${CERTS_DIR}/server.csr"
SRV_CRT="${CERTS_DIR}/server.crt"
FULLCHAIN="${CERTS_DIR}/fullchain.pem"

if [[ "${FORCE}" -eq 1 ]]; then
  rm -f "${CA_KEY}" "${CA_CRT}" "${CA_SRL}" "${SRV_KEY}" "${SRV_CSR}" "${SRV_CRT}" "${FULLCHAIN}"
fi

# 1. Crear CA raíz local si no existe (reutilizable para no reinstalar en clientes)
if [[ ! -f "${CA_KEY}" || ! -f "${CA_CRT}" ]]; then
  echo "[1/3] Generando Autoridad Certificadora (CA) local Biblio-TK..."
  openssl genrsa -out "${CA_KEY}" 4096 >/dev/null 2>&1
  chmod 600 "${CA_KEY}"
  openssl req -x509 -new -nodes -key "${CA_KEY}" -sha256 -days 1825 \
    -subj "/C=MX/O=Biblio-TK/OU=Infraestructura/CN=Biblio-TK Local Root CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,digitalSignature,cRLSign,keyCertSign" \
    -out "${CA_CRT}" >/dev/null 2>&1
else
  echo "[1/3] Reutilizando CA local existente en ${CA_CRT}."
fi

# 2. Preparar archivo temporal de extensiones SAN (Subject Alternative Name)
SAN_ENTRIES=(
  "DNS:localhost"
  "DNS:bibliotk.local"
  "DNS:*.bibliotk.local"
  "IP:127.0.0.1"
  "IP:::1"
)

if [[ -n "${DOMAIN}" && "${DOMAIN}" != "localhost" && "${DOMAIN}" != "bibliotk.local" ]]; then
  SAN_ENTRIES+=("DNS:${DOMAIN}")
fi

if [[ -n "${LAN_IP}" ]]; then
  SAN_ENTRIES+=("IP:${LAN_IP}")
fi

SAN_LIST="$(IFS=,; echo "${SAN_ENTRIES[*]}")"

TMP_EXT="$(mktemp)"
trap 'rm -f "${TMP_EXT}" "${SRV_CSR}" "${SRV_CRT}"' EXIT

cat > "${TMP_EXT}" <<EOF
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, nonRepudiation, keyEncipherment, dataEncipherment
extendedKeyUsage = serverAuth
subjectAltName = ${SAN_LIST}
EOF

# 3. Generar llave privada y certificado del servidor firmado por la CA local
echo "[2/3] Generando clave privada y CSR para '${DOMAIN}' (${SAN_LIST})..."
openssl genrsa -out "${SRV_KEY}" 2048 >/dev/null 2>&1
chmod 600 "${SRV_KEY}"

openssl req -new -key "${SRV_KEY}" \
  -subj "/C=MX/O=Biblio-TK/OU=Servicios Web/CN=${DOMAIN}" \
  -out "${SRV_CSR}" >/dev/null 2>&1

echo "[3/3] Firmando certificado SSL/TLS (vigencia 825 días)..."
openssl x509 -req -in "${SRV_CSR}" -CA "${CA_CRT}" -CAkey "${CA_KEY}" \
  -CAcreateserial -CAserial "${CA_SRL}" \
  -out "${SRV_CRT}" -days 825 -sha256 -extfile "${TMP_EXT}" >/dev/null 2>&1

cat "${SRV_CRT}" "${CA_CRT}" > "${FULLCHAIN}"
chmod 644 "${FULLCHAIN}" "${CA_CRT}"

echo ""
echo "Certificados generados correctamente en: ${CERTS_DIR}"
echo "  - Certificado cadena completa : ${FULLCHAIN}"
echo "  - Llave privada (chmod 600)   : ${SRV_KEY}"
echo "  - CA local para dispositivos  : ${CA_CRT}"
