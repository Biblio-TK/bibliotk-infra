#!/usr/bin/env bash
# =============================================================================
# Script de Restauración Segura de Base de Datos PostgreSQL - Biblio-TK
# Características:
#   - Soporta .dump, .dump.enc, .sql.gz, .sql.gz.enc, .sql y .sql.enc
#   - Valida descifrado e integridad (pg_restore --list / gzip -t) antes de tocar la BD
#   - Exige confirmación interactiva (o --force / -f)
#   - Toma respaldo preventivo automático (--pre-restore) antes de restaurar
#
# Uso:
#   ./scripts/restore-db.sh [--force|-f] [--no-backup] <ruta_al_archivo>
# =============================================================================

set -euo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
fi

DB_HOST="${DB_HOST:-db}"
DB_PORT="${DB_PORT:-5432}"
DB_USER="${DB_USER:-admin}"
DB_PASSWORD="${DB_PASSWORD:-admin123}"
DB_NAME="${DB_NAME:-app_db}"
BACKUP_EXEC_MODE="${BACKUP_EXEC_MODE:-auto}"

FORCE=0
NO_BACKUP=0
BACKUP_FILE=""

while [ $# -gt 0 ]; do
  case "$1" in
    --force|-f)
      FORCE=1
      shift
      ;;
    --no-backup)
      NO_BACKUP=1
      shift
      ;;
    --help|-h)
      cat <<EOF
Uso: $0 [--force|-f] [--no-backup] <ruta_al_archivo>

Formatos soportados:
  .dump / .dump.enc       Formato binario comprimido de pg_dump -Fc
  .sql.gz / .sql.gz.enc   SQL plano comprimido con gzip
  .sql / .sql.enc         SQL plano

Opciones:
  -f, --force    Omite la confirmación interactiva
  --no-backup    Omite el respaldo preventivo previo a la restauración
EOF
      exit 0
      ;;
    -*)
      echo "[ERROR] Opción desconocida: $1" >&2
      exit 1
      ;;
    *)
      if [ -n "${BACKUP_FILE}" ]; then
        echo "[ERROR] Argumento inesperado: $1" >&2
        exit 1
      fi
      BACKUP_FILE="$1"
      shift
      ;;
  esac
done

if [ -z "${BACKUP_FILE}" ]; then
  echo "[ERROR] Debes indicar la ruta del archivo de respaldo a restaurar." >&2
  echo "Uso: $0 [--force|-f] [--no-backup] backups/daily/archivo.dump[.enc]" >&2
  exit 1
fi

if [ ! -f "${BACKUP_FILE}" ] || [ ! -s "${BACKUP_FILE}" ]; then
  echo "[ERROR] El archivo '${BACKUP_FILE}' no existe o está vacío." >&2
  exit 1
fi

is_direct_mode() {
  if [ "${BACKUP_EXEC_MODE}" = "direct" ]; then
    return 0
  fi
  if [ "${BACKUP_EXEC_MODE}" = "compose" ]; then
    return 1
  fi
  [ -f "/.dockerenv" ]
}

resolve_encryption_key() {
  local key_file="${BACKUP_ENCRYPTION_KEY_FILE:-}"
  local key_val="${BACKUP_ENCRYPTION_KEY:-}"

  if [ -n "${key_file}" ]; then
    if [ ! -r "${key_file}" ]; then
      echo "[ERROR] BACKUP_ENCRYPTION_KEY_FILE ('${key_file}') no existe o no es legible." >&2
      exit 1
    fi
    key_val="$(tr -d '\r\n' < "${key_file}")"
    if [ -z "${key_val}" ]; then
      echo "[ERROR] BACKUP_ENCRYPTION_KEY_FILE ('${key_file}') está vacío." >&2
      exit 1
    fi
  fi

  printf '%s' "${key_val}"
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

WORK_FILE="${BACKUP_FILE}"
PLAIN_EXT="${BACKUP_FILE}"

# 1. Descifrar si termina en .enc (sin tocar la base de datos si la clave falla)
if [[ "${BACKUP_FILE}" == *.enc ]]; then
  if ! command -v openssl >/dev/null 2>&1; then
    echo "[ERROR] Se requiere 'openssl' para descifrar '${BACKUP_FILE}'." >&2
    exit 1
  fi

  ENCRYPTION_KEY="$(resolve_encryption_key)"
  if [ -z "${ENCRYPTION_KEY}" ]; then
    echo "[ERROR] El archivo está cifrado (.enc) pero no se definió BACKUP_ENCRYPTION_KEY ni BACKUP_ENCRYPTION_KEY_FILE." >&2
    exit 1
  fi

  PLAIN_EXT="${BACKUP_FILE%.enc}"
  DECRYPTED_FILE="${TMP_DIR}/decrypted_$(basename "${PLAIN_EXT}")"
  echo "[INFO] Descifrando respaldo '${BACKUP_FILE}'..."
  if ! openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
    -in "${BACKUP_FILE}" -out "${DECRYPTED_FILE}" -pass "fd:3" 3<<<"${ENCRYPTION_KEY}" 2>/dev/null; then
    echo "[ERROR] Falló el descifrado de '${BACKUP_FILE}'. Verifica BACKUP_ENCRYPTION_KEY." >&2
    exit 1
  fi
  WORK_FILE="${DECRYPTED_FILE}"
fi

# 2. Detectar formato y validar integridad previa sin alterar la BD
FORMAT=""
case "${PLAIN_EXT}" in
  *.dump)
    FORMAT="custom"
    echo "[INFO] Verificando integridad del dump binario (pg_restore --list)..."
    if is_direct_mode; then
      pg_restore --list "${WORK_FILE}" >/dev/null
    else
      docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db pg_restore --list < "${WORK_FILE}" >/dev/null
    fi
    ;;
  *.sql.gz)
    FORMAT="sql.gz"
    echo "[INFO] Verificando integridad del archivo comprimido (gzip -t)..."
    gzip -t "${WORK_FILE}"
    ;;
  *.sql)
    FORMAT="sql"
    if [ ! -s "${WORK_FILE}" ]; then
      echo "[ERROR] El archivo SQL está vacío." >&2
      exit 1
    fi
    ;;
  *)
    echo "[ERROR] Formato no soportado para '${BACKUP_FILE}'. Usa .dump, .sql.gz, .sql o sus variantes .enc." >&2
    exit 1
    ;;
esac

# 3. Confirmación interactiva antes de modificar datos
if [ "${FORCE}" -ne 1 ]; then
  if [ ! -t 0 ]; then
    echo "[ERROR] Se requiere confirmación interactiva en terminal (o pasa --force)." >&2
    exit 1
  fi

  echo "============================================================================="
  echo "  ADVERTENCIA: Restauración destructiva sobre PostgreSQL"
  echo "  Base de datos destino : ${DB_NAME} (usuario: ${DB_USER})"
  echo "  Archivo a restaurar   : ${BACKUP_FILE} (formato: ${FORMAT})"
  echo "============================================================================="
  read -r -p "Escribe 'SI' para confirmar la restauración: " CONFIRM
  if [ "${CONFIRM}" != "SI" ]; then
    echo "[INFO] Restauración cancelada por el usuario."
    exit 0
  fi
fi

# 4. Respaldo preventivo automático previo a sobreescribir
PRE_RESTORE_PATH=""
if [ "${NO_BACKUP}" -ne 1 ]; then
  echo "[INFO] Generando respaldo preventivo previo a la restauración..."
  PRE_RESTORE_PATH="$("${SCRIPT_DIR}/backup-db.sh" --pre-restore --print-path)"
  echo "[INFO] Respaldo preventivo listo en: ${PRE_RESTORE_PATH}"
fi

# 5. Ejecutar restauración
echo "[INFO] Restaurando '${BACKUP_FILE}' sobre la base de datos '${DB_NAME}'..."

RESTORE_STATUS=0
case "${FORMAT}" in
  custom)
    if is_direct_mode; then
      PGPASSWORD="${DB_PASSWORD}" pg_restore \
        -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" \
        --clean --if-exists --no-owner --no-privileges --exit-on-error "${WORK_FILE}" || RESTORE_STATUS=$?
    else
      docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db \
        pg_restore -U "${DB_USER}" -d "${DB_NAME}" \
        --clean --if-exists --no-owner --no-privileges --exit-on-error < "${WORK_FILE}" || RESTORE_STATUS=$?
    fi
    ;;
  sql.gz)
    if is_direct_mode; then
      gzip -dc "${WORK_FILE}" | PGPASSWORD="${DB_PASSWORD}" psql \
        -h "${DB_HOST}" -p "${DB_PORT}" -v ON_ERROR_STOP=1 -U "${DB_USER}" -d "${DB_NAME}" || RESTORE_STATUS=$?
    else
      gzip -dc "${WORK_FILE}" | docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db \
        psql -v ON_ERROR_STOP=1 -U "${DB_USER}" -d "${DB_NAME}" || RESTORE_STATUS=$?
    fi
    ;;
  sql)
    if is_direct_mode; then
      PGPASSWORD="${DB_PASSWORD}" psql \
        -h "${DB_HOST}" -p "${DB_PORT}" -v ON_ERROR_STOP=1 -U "${DB_USER}" -d "${DB_NAME}" < "${WORK_FILE}" || RESTORE_STATUS=$?
    else
      docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db \
        psql -v ON_ERROR_STOP=1 -U "${DB_USER}" -d "${DB_NAME}" < "${WORK_FILE}" || RESTORE_STATUS=$?
    fi
    ;;
esac

if [ "${RESTORE_STATUS}" -ne 0 ]; then
  echo "[ERROR] La restauración falló (código ${RESTORE_STATUS})." >&2
  if [ -n "${PRE_RESTORE_PATH}" ]; then
    echo "[INFO] Puedes revertir usando el respaldo preventivo: $0 --force --no-backup \"${PRE_RESTORE_PATH}\"" >&2
  fi
  exit "${RESTORE_STATUS}"
fi

echo "[OK] Base de datos '${DB_NAME}' restaurada exitosamente."
