#!/usr/bin/env bash
# =============================================================================
# Script de Restauración de Base de Datos PostgreSQL - Biblio-TK
# Uso: ./scripts/restore-db.sh <ruta_al_archivo.sql>
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [ $# -lt 1 ]; then
  echo "[ERROR] Debes indicar el archivo .sql a restaurar."
  echo "Uso: $0 backups/archivo_respaldo.sql"
  exit 1
fi

BACKUP_FILE="$1"

if [ ! -f "${BACKUP_FILE}" ]; then
  echo "[ERROR] El archivo '${BACKUP_FILE}' no existe."
  exit 1
fi

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
fi

DB_USER="${DB_USER:-admin}"
DB_NAME="${DB_NAME:-app_db}"

echo "[INFO] Restaurando respaldo '${BACKUP_FILE}' en la base de datos '${DB_NAME}'..."
docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db \
  psql -v ON_ERROR_STOP=1 -U "${DB_USER}" -d "${DB_NAME}" < "${BACKUP_FILE}"

echo "[OK] Base de datos '${DB_NAME}' restaurada exitosamente."
