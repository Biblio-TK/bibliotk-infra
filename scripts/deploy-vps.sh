#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Despliegue atómico en VPS para Biblio-TK (CD Opción 1 - GHCR + Docker Compose)
# Uso: ./scripts/deploy-vps.sh <backend|frontend|infra|all>
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "$INFRA_DIR"

TARGET="${1:-}"
ENV_FILE="${PROD_ENV_FILE:-.env.prod}"
COMPOSE_FILE="docker-compose.prod.yml"
LOCK_FILE="${DEPLOY_LOCK_FILE:-/tmp/bibliotk-deploy.lock}"
HEALTH_TIMEOUT_SECONDS="${HEALTH_TIMEOUT_SECONDS:-90}"

if [[ -z "$TARGET" ]]; then
  echo "Uso: $0 <backend|frontend|infra|all>" >&2
  exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Error: No se encontró el archivo de entorno '$ENV_FILE' en '$INFRA_DIR'." >&2
  exit 1
fi

compose() {
  docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" "$@"
}

read_env_var() {
  local key="$1"
  local default_val="${2:-}"
  local val=""
  val="$(grep -E "^${key}=" "$ENV_FILE" | tail -n 1 | cut -d'=' -f2- || true)"
  val="${val%\"}"
  val="${val#\"}"
  val="${val%\'}"
  val="${val#\'}"
  if [[ -n "$val" ]]; then
    printf '%s' "$val"
  else
    printf '%s' "$default_val"
  fi
}

wait_for_healthy() {
  local container_name="$1"
  local elapsed=0
  local status=""

  while (( elapsed < HEALTH_TIMEOUT_SECONDS )); do
    status="$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$container_name" 2>/dev/null || echo "missing")"
    if [[ "$status" == "healthy" ]]; then
      echo "[deploy-vps] Contenedor '$container_name' saludable tras ${elapsed}s."
      return 0
    fi
    if [[ "$status" == "unhealthy" || "$status" == "exited" || "$status" == "dead" ]]; then
      echo "[deploy-vps] Error: '$container_name' reportó estado '$status'." >&2
      return 1
    fi
    sleep 3
    elapsed=$((elapsed + 3))
  done

  echo "[deploy-vps] Timeout (${HEALTH_TIMEOUT_SECONDS}s) esperando que '$container_name' pase a healthy (último estado: ${status})." >&2
  return 1
}

deploy_app_service() {
  local service="$1"
  local container_name=""
  local image_var=""
  local default_image=""

  case "$service" in
    backend)
      container_name="bibliotk-backend-prod"
      image_var="BACKEND_IMAGE"
      default_image="ghcr.io/biblio-tk/bibliotk-backend:develop"
      ;;
    frontend)
      container_name="bibliotk-frontend-prod"
      image_var="FRONTEND_IMAGE"
      default_image="ghcr.io/biblio-tk/bibliotk-frontend:develop"
      ;;
    *)
      echo "Servicio de aplicación no soportado: '$service'." >&2
      exit 1
      ;;
  esac

  local target_image
  target_image="$(read_env_var "$image_var" "$default_image")"
  local prev_image_id=""
  prev_image_id="$(docker inspect --format '{{.Image}}' "$container_name" 2>/dev/null || true)"

  echo "[deploy-vps] Validando configuración Compose..."
  compose config -q

  echo "[deploy-vps] Descargando imagen actualizada para '$service' ($target_image)..."
  compose pull "$service"

  echo "[deploy-vps] Recreando contenedor '$container_name' sin afectar dependencias..."
  compose up -d --no-deps --no-build "$service"

  if ! wait_for_healthy "$container_name"; then
    echo "[deploy-vps] Últimos logs de '$container_name':" >&2
    docker logs --tail 50 "$container_name" >&2 || true

    local new_image_id=""
    new_image_id="$(docker inspect --format '{{.Image}}' "$container_name" 2>/dev/null || true)"

    if [[ -n "$prev_image_id" && "$prev_image_id" != "$new_image_id" ]]; then
      echo "[deploy-vps] Ejecutando rollback automático a la imagen previa ($prev_image_id)..." >&2
      docker tag "$prev_image_id" "$target_image"
      compose up -d --no-deps --no-build "$service" || true
      wait_for_healthy "$container_name" || true
    fi
    return 1
  fi

  echo "[deploy-vps] Limpiando imágenes huérfanas..."
  docker image prune -f >/dev/null 2>&1 || true
  echo "[deploy-vps] Despliegue de '$service' completado con éxito."
}

deploy_infra() {
  echo "[deploy-vps] Actualizando repositorio bibliotk-infra (develop)..."
  git pull --ff-only origin develop

  echo "[deploy-vps] Validando configuración Compose..."
  compose config -q

  echo "[deploy-vps] Ejecutando migraciones Flyway (solo database/migrations/)..."
  compose up -d db
  wait_for_healthy "bibliotk-db-prod"
  compose run --rm flyway migrate

  if docker ps --format '{{.Names}}' | grep -qx 'bibliotk-nginx-prod'; then
    echo "[deploy-vps] Validando y recargando Nginx..."
    docker exec bibliotk-nginx-prod nginx -t
    docker exec bibliotk-nginx-prod nginx -s reload
  fi

  echo "[deploy-vps] Actualización de infraestructura completada."
}

exec 200>"$LOCK_FILE"
echo "[deploy-vps] Esperando lock de despliegue ($LOCK_FILE)..."
flock -w 300 200

case "$TARGET" in
  backend)
    deploy_app_service backend
    ;;
  frontend)
    deploy_app_service frontend
    ;;
  infra)
    deploy_infra
    ;;
  all)
    deploy_infra
    deploy_app_service backend
    deploy_app_service frontend
    ;;
  *)
    echo "Objetivo inválido '$TARGET'. Uso: $0 <backend|frontend|infra|all>" >&2
    exit 1
    ;;
esac
