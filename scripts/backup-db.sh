#!/usr/bin/env bash
# =============================================================================
# Script de Respaldo Automatizado de Base de Datos PostgreSQL - Biblio-TK
# Características:
#   - Compresión binaria pg_dump (-Fc -Z 6) con verificación de integridad
#   - Cifrado opcional en reposo con OpenSSL (AES-256-CBC + PBKDF2 + salt)
#   - Política de retención GFS (7 diarios / 4 semanales por defecto)
#   - Modo dual: directo en contenedor (db-backup) o vía docker compose exec
#
# Uso:
#   ./scripts/backup-db.sh [nombre_archivo_opcional]
#   ./scripts/backup-db.sh [--weekly] [--pre-restore] [--no-rotate] [--print-path] [--output RUTA]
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

BACKUP_DIR="${BACKUP_DIR:-${ROOT_DIR}/backups}"
DB_HOST="${DB_HOST:-db}"
DB_PORT="${DB_PORT:-5432}"
DB_USER="${DB_USER:-admin}"
DB_PASSWORD="${DB_PASSWORD:-admin123}"
DB_NAME="${DB_NAME:-app_db}"

BACKUP_RETENTION_DAILY="${BACKUP_RETENTION_DAILY:-7}"
BACKUP_RETENTION_WEEKLY="${BACKUP_RETENTION_WEEKLY:-4}"
BACKUP_RETENTION_PRERESTORE="${BACKUP_RETENTION_PRERESTORE:-5}"
BACKUP_WEEKLY_DAY="${BACKUP_WEEKLY_DAY:-7}"
BACKUP_EXEC_MODE="${BACKUP_EXEC_MODE:-auto}"

MODE="daily"
FORCE_WEEKLY=0
NO_ROTATE=0
PRINT_PATH=0
CUSTOM_OUTPUT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --weekly)
      FORCE_WEEKLY=1
      shift
      ;;
    --pre-restore)
      MODE="pre-restore"
      shift
      ;;
    --no-rotate)
      NO_ROTATE=1
      shift
      ;;
    --print-path)
      PRINT_PATH=1
      shift
      ;;
    --output|-o)
      if [ $# -lt 2 ]; then
        echo "[ERROR] La opción $1 requiere una ruta o nombre de archivo." >&2
        exit 1
      fi
      CUSTOM_OUTPUT="$2"
      shift 2
      ;;
    --help|-h)
      cat <<EOF
Uso: $0 [opciones] [nombre_archivo_opcional]

Opciones:
  --weekly           Guarda también copia en backups/weekly/ con retención semanal
  --pre-restore      Guarda respaldo preventivo en backups/pre-restore/
  --no-rotate        Omite la limpieza automática por retención
  --print-path       Imprime únicamente la ruta final en stdout (logs a stderr)
  -o, --output RUTA  Ruta o nombre personalizado del respaldo
EOF
      exit 0
      ;;
    -*)
      echo "[ERROR] Opción desconocida: $1" >&2
      exit 1
      ;;
    *)
      if [ -n "${CUSTOM_OUTPUT}" ]; then
        echo "[ERROR] Argumento inesperado: $1" >&2
        exit 1
      fi
      CUSTOM_OUTPUT="$1"
      shift
      ;;
  esac
done

log_info() {
  local msg="[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"
  if [ "${PRINT_PATH}" -eq 1 ]; then
    echo "${msg}" >&2
  else
    echo "${msg}"
  fi
}

log_err() {
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [ERROR] $*" >&2
}

sync_ownership() {
  local target="$1"
  if [ "$(id -u)" -eq 0 ] && [ -d "${BACKUP_DIR}" ]; then
    local owner=""
    owner="$(stat -c '%u:%g' "${BACKUP_DIR}" 2>/dev/null || stat -f '%u:%g' "${BACKUP_DIR}" 2>/dev/null || true)"
    if [ -n "${owner}" ]; then
      chown "${owner}" "${target}" 2>/dev/null || true
    fi
  fi
}

ensure_backup_dir() {
  local dir="$1"
  if [ ! -d "${dir}" ]; then
    mkdir -p "${dir}"
    chmod 750 "${dir}"
    sync_ownership "${dir}"
  fi
}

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
      log_err "BACKUP_ENCRYPTION_KEY_FILE ('${key_file}') no existe o no es legible."
      exit 1
    fi
    key_val="$(tr -d '\r\n' < "${key_file}")"
    if [ -z "${key_val}" ]; then
      log_err "BACKUP_ENCRYPTION_KEY_FILE ('${key_file}') está vacío."
      exit 1
    fi
  fi

  printf '%s' "${key_val}"
}

run_pg_dump() {
  local out_file="$1"
  if is_direct_mode; then
    PGPASSWORD="${DB_PASSWORD}" pg_dump \
      -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" \
      -Fc -Z 6 --no-owner --no-privileges > "${out_file}"
  else
    docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db \
      pg_dump -U "${DB_USER}" -d "${DB_NAME}" \
      -Fc -Z 6 --no-owner --no-privileges > "${out_file}"
  fi
}

verify_dump_integrity() {
  local dump_file="$1"
  local toc_count=0

  if [ ! -s "${dump_file}" ]; then
    log_err "El archivo de respaldo generado está vacío."
    exit 1
  fi

  if is_direct_mode; then
    toc_count="$(pg_restore --list "${dump_file}" | grep -vc '^;' || true)"
  else
    toc_count="$(docker compose -f "${ROOT_DIR}/docker-compose.yml" exec -T db pg_restore --list < "${dump_file}" | grep -vc '^;' || true)"
  fi

  if [ "${toc_count}" -le 0 ]; then
    log_err "La verificación pg_restore --list no encontró objetos válidos en el respaldo."
    exit 1
  fi

  log_info "[VERIFY] Integridad verificada con pg_restore --list (${toc_count} objetos en catálogo)."
}

rotate_directory() {
  local dir="$1"
  local keep="$2"
  local deleted=0
  local idx=0

  if [ ! -d "${dir}" ] || [ "${keep}" -le 0 ]; then
    return 0
  fi

  while IFS= read -r file; do
    [ -n "${file}" ] || continue
    idx=$((idx + 1))
    if [ "${idx}" -gt "${keep}" ]; then
      rm -f "${file}"
      deleted=$((deleted + 1))
    fi
  done < <(ls -1t "${dir}"/*.dump "${dir}"/*.dump.enc "${dir}"/*.sql "${dir}"/*.sql.gz "${dir}"/*.sql.enc "${dir}"/*.sql.gz.enc 2>/dev/null || true)

  if [ "${deleted}" -gt 0 ]; then
    log_info "[RETENTION] Purgados ${deleted} respaldo(s) antiguo(s) en ${dir} (retención: ${keep})."
  fi
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
ENCRYPTION_KEY="$(resolve_encryption_key)"
IS_ENCRYPTED=0
if [ -n "${ENCRYPTION_KEY}" ]; then
  if ! command -v openssl >/dev/null 2>&1; then
    log_err "Se configuró cifrado pero 'openssl' no está disponible."
    exit 1
  fi
  IS_ENCRYPTED=1
fi

EXT=".dump"
if [ "${IS_ENCRYPTED}" -eq 1 ]; then
  EXT=".dump.enc"
fi

if [ -n "${CUSTOM_OUTPUT}" ]; then
  case "${CUSTOM_OUTPUT}" in
    */*)
      OUTPUT_PATH="${CUSTOM_OUTPUT}"
      ;;
    *)
      OUTPUT_PATH="${BACKUP_DIR}/${CUSTOM_OUTPUT}"
      ;;
  esac
  if [ "${IS_ENCRYPTED}" -eq 1 ] && [[ "${OUTPUT_PATH}" != *.enc ]]; then
    OUTPUT_PATH="${OUTPUT_PATH}.enc"
  fi
  ensure_backup_dir "$(dirname "${OUTPUT_PATH}")"
else
  if [ "${MODE}" = "pre-restore" ]; then
    TARGET_DIR="${BACKUP_DIR}/pre-restore"
    PREFIX="pre_restore_${DB_NAME}_${TIMESTAMP}"
  else
    TARGET_DIR="${BACKUP_DIR}/daily"
    PREFIX="backup_${DB_NAME}_${TIMESTAMP}"
  fi
  ensure_backup_dir "${BACKUP_DIR}"
  ensure_backup_dir "${TARGET_DIR}"
  OUTPUT_PATH="${TARGET_DIR}/${PREFIX}${EXT}"
  if [ -e "${OUTPUT_PATH}" ]; then
    OUTPUT_PATH="${TARGET_DIR}/${PREFIX}_$$${EXT}"
  fi
fi

TMP_DUMP="${TMP_DIR}/raw.dump"
TMP_FINAL="${TMP_DIR}/final${EXT}"

log_info "[INFO] Iniciando respaldo de '${DB_NAME}' (modo: ${MODE}, formato: custom -Fc, cifrado: $([ "${IS_ENCRYPTED}" -eq 1 ] && echo 'AES-256-CBC' || echo 'desactivado'))..."
run_pg_dump "${TMP_DUMP}"
verify_dump_integrity "${TMP_DUMP}"

if [ "${IS_ENCRYPTED}" -eq 1 ]; then
  openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt \
    -in "${TMP_DUMP}" -out "${TMP_FINAL}" -pass "fd:3" 3<<<"${ENCRYPTION_KEY}"
  if [ ! -s "${TMP_FINAL}" ] || [ "$(head -c 8 "${TMP_FINAL}")" != "Salted__" ]; then
    log_err "El cifrado OpenSSL falló o no produjo un archivo válido."
    exit 1
  fi
else
  mv "${TMP_DUMP}" "${TMP_FINAL}"
fi

mv "${TMP_FINAL}" "${OUTPUT_PATH}"
chmod 640 "${OUTPUT_PATH}"
sync_ownership "${OUTPUT_PATH}"

FILE_BYTES="$(wc -c < "${OUTPUT_PATH}" | tr -d ' ')"
SHA256_SUM="$(sha256sum "${OUTPUT_PATH}" | awk '{print $1}')"
log_info "[OK] Respaldo generado: ${OUTPUT_PATH} (${FILE_BYTES} bytes, sha256=${SHA256_SUM})"

if [ "${NO_ROTATE}" -eq 0 ] && [ -z "${CUSTOM_OUTPUT}" ]; then
  if [ "${MODE}" = "pre-restore" ]; then
    rotate_directory "${BACKUP_DIR}/pre-restore" "${BACKUP_RETENTION_PRERESTORE}"
  else
    rotate_directory "${BACKUP_DIR}/daily" "${BACKUP_RETENTION_DAILY}"

    DAY_OF_WEEK="$(date +%u)"
    if [ "${FORCE_WEEKLY}" -eq 1 ] || [ "${DAY_OF_WEEK}" -eq "${BACKUP_WEEKLY_DAY}" ]; then
      WEEKLY_DIR="${BACKUP_DIR}/weekly"
      ensure_backup_dir "${WEEKLY_DIR}"
      WEEKLY_PATH="${WEEKLY_DIR}/$(basename "${OUTPUT_PATH}")"
      cp -p "${OUTPUT_PATH}" "${WEEKLY_PATH}"
      sync_ownership "${WEEKLY_PATH}"
      log_info "[WEEKLY] Copia semanal almacenada en: ${WEEKLY_PATH}"
      rotate_directory "${WEEKLY_DIR}" "${BACKUP_RETENTION_WEEKLY}"
    fi
  fi
fi

if [ "${PRINT_PATH}" -eq 1 ]; then
  printf '%s\n' "${OUTPUT_PATH}"
fi
