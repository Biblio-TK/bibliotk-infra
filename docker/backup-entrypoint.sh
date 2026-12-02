#!/usr/bin/env bash
# =============================================================================
# Entrypoint Cron para Respaldos Automatizados de PostgreSQL - Biblio-TK
# =============================================================================
set -euo pipefail

BACKUP_CRON="${BACKUP_CRON:-0 2 * * *}"
BACKUP_DIR="${BACKUP_DIR:-/backups}"
ENV_FILE="/tmp/backup.env"

mkdir -p "${BACKUP_DIR}/daily" "${BACKUP_DIR}/weekly" "${BACKUP_DIR}/pre-restore"
if [ "$(id -u)" -eq 0 ] && [ -d "${BACKUP_DIR}" ]; then
  OWNER="$(stat -c '%u:%g' "${BACKUP_DIR}" 2>/dev/null || true)"
  chmod 750 "${BACKUP_DIR}/daily" "${BACKUP_DIR}/weekly" "${BACKUP_DIR}/pre-restore"
  if [ -n "${OWNER}" ]; then
    chown "${OWNER}" "${BACKUP_DIR}/daily" "${BACKUP_DIR}/weekly" "${BACKUP_DIR}/pre-restore" 2>/dev/null || true
  fi
fi

umask 077
: > "${ENV_FILE}"
for var_name in \
  TZ \
  BACKUP_EXEC_MODE \
  BACKUP_DIR \
  DB_HOST \
  DB_PORT \
  DB_USER \
  DB_PASSWORD \
  DB_NAME \
  BACKUP_RETENTION_DAILY \
  BACKUP_RETENTION_WEEKLY \
  BACKUP_RETENTION_PRERESTORE \
  BACKUP_WEEKLY_DAY \
  BACKUP_ENCRYPTION_KEY \
  BACKUP_ENCRYPTION_KEY_FILE
do
  if [ -n "${!var_name+x}" ]; then
    printf 'export %s=%q\n' "${var_name}" "${!var_name}" >> "${ENV_FILE}"
  fi
done
chmod 600 "${ENV_FILE}"

cat > /etc/crontabs/root <<EOF
${BACKUP_CRON} /bin/bash -c '. ${ENV_FILE} && /usr/local/bin/backup-db.sh' >> /proc/1/fd/1 2>&1
EOF
chmod 600 /etc/crontabs/root

CIPHER_STATUS="desactivado"
if [ -n "${BACKUP_ENCRYPTION_KEY_FILE:-}" ] || [ -n "${BACKUP_ENCRYPTION_KEY:-}" ]; then
  CIPHER_STATUS="AES-256-CBC (PBKDF2)"
fi

echo "[INFO] Servicio db-backup inicializado."
echo "[INFO] Programación cron : ${BACKUP_CRON} (TZ=${TZ:-UTC})"
echo "[INFO] Retención         : ${BACKUP_RETENTION_DAILY:-7} diarios / ${BACKUP_RETENTION_WEEKLY:-4} semanales (día ${BACKUP_WEEKLY_DAY:-7})"
echo "[INFO] Cifrado en reposo : ${CIPHER_STATUS}"

exec crond -f -l 2
