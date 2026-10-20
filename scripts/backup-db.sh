#!/usr/bin/env bash
# =============================================================================
# Script de Respaldo de Base de Datos PostgreSQL - Biblio-TK
# Uso: ./scripts/backup-db.sh [nombre_archivo_opcional.sql]
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BACKUP_DIR="${ROOT_DIR}/backups"

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
fi

DB_USER="${DB_USER:-admin}"
DB_NAME="${DB_NAME:-app_db}"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
FILENAME="${1:-backup_${DB_NAME}_${TIMESTAMP}.sql}"
OUTPUT_PATH="${BACKUP_DIR}/${FILENAME}"

mkdir -p "${BACKUP_DIR}"

echo "[INFO] Iniciando respaldo de la base de datos '${DB_NAME}'..."
docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db \
  pg_dump -U "${DB_USER}" -d "${DB_NAME}" --clean --if-exists --no-owner --no-privileges \
  > "${OUTPUT_PATH}"

echo "[OK] Respaldo generado exitosamente en: ${OUTPUT_PATH}"
