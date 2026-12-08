# =============================================================================
# Makefile de Automatización de Infraestructura - Biblio-TK
# =============================================================================

PROD_ENV_FILE ?= $(if $(wildcard .env.prod),.env.prod,.env)
PROD_COMPOSE = docker compose --env-file $(PROD_ENV_FILE) -f docker-compose.prod.yml

.PHONY: help up-db up-storage up-full up-prod up-prod-ghcr down-prod logs-prod config-prod seed-prod gen-ssl migrate reset-db logs down backup backup-weekly restore mailpit

.DEFAULT_GOAL := help

help: ## Muestra esta ayuda con los comandos disponibles
	@echo "====================================================================="
	@echo "  Biblio-TK Infraestructura - Comandos Disponibles"
	@echo "====================================================================="
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

up-storage: ## Levanta MinIO e inicializa el bucket público de uploads
	docker compose up -d minio
	docker compose run --rm minio-init

up-db: ## Levanta PostgreSQL (db), MinIO, Mailpit, ejecuta migraciones Flyway y levanta Adminer
	docker compose up -d db adminer minio mailpit
	docker compose run --rm flyway migrate
	docker compose run --rm minio-init

up-full: ## Levanta todos los servicios del ecosistema en desarrollo (BD, Flyway, MinIO, Adminer, Backend, Frontend, Nginx)
	docker compose --profile full up -d --build

up-prod: ## Compila y levanta el stack standalone de producción usando .env.prod y docker-compose.prod.yml
	$(PROD_COMPOSE) up -d --build

up-prod-ghcr: ## Descarga imágenes precompiladas de GHCR y levanta el stack standalone de producción
	$(PROD_COMPOSE) pull db flyway minio minio-init nginx backend frontend
	$(PROD_COMPOSE) build db-backup
	$(PROD_COMPOSE) up -d --no-build

down-prod: ## Detiene y elimina los contenedores del stack standalone de producción
	$(PROD_COMPOSE) down --remove-orphans

logs-prod: ## Muestra logs en tiempo real del stack de producción
	$(PROD_COMPOSE) logs -f

config-prod: ## Valida la configuración standalone de producción contra PROD_ENV_FILE
	$(PROD_COMPOSE) config -q

seed-prod: ## Carga datos semilla idempotentes (R__seed_dev_data.sql y dist/database/seed.js) en producción
	@DB_USER=$$(grep -E '^DB_USER=' $(PROD_ENV_FILE) | tail -n 1 | cut -d'=' -f2- | tr -d "\"'"); \
	DB_NAME=$$(grep -E '^DB_NAME=' $(PROD_ENV_FILE) | tail -n 1 | cut -d'=' -f2- | tr -d "\"'"); \
	docker exec -i bibliotk-db-prod psql -v ON_ERROR_STOP=1 -U "$$DB_USER" -d "$$DB_NAME" < database/seeds/R__seed_dev_data.sql
	docker exec bibliotk-backend-prod node dist/database/seed.js

gen-ssl: ## Genera CA local y certificado SSL/TLS autofirmado (SAN) en nginx/certs/
	./scripts/generate-ssl-certs.sh

migrate: ## Ejecuta Flyway para aplicar nuevas migraciones V2__, V3__ o seeds R__
	docker compose run --rm flyway migrate

reset-db: ## Destruye volúmenes y reconstruye la BD limpia desde V1__initial_schema.sql
	docker compose --profile full down -v --remove-orphans
	$(MAKE) up-db

logs: ## Muestra logs en tiempo real de los contenedores activos
	docker compose --profile full logs -f

down: ## Detiene y elimina los contenedores activos
	docker compose --profile full down --remove-orphans

backup: ## Ejecuta un respaldo comprimido (y cifrado si aplica) hacia ./backups/daily/
	./scripts/backup-db.sh

backup-weekly: ## Ejecuta un respaldo diario + copia semanal en ./backups/weekly/
	./scripts/backup-db.sh --weekly

restore: ## Restaura un respaldo (.dump, .sql.gz, .sql o .enc) (Uso: make restore FILE=backups/daily/archivo.dump [FORCE=1])
	./scripts/restore-db.sh $(if $(FORCE),--force,) $(FILE)

mailpit: ## Muestra y abre la interfaz web de Mailpit (http://localhost:8025)
	@PORT=$${MAILPIT_UI_PORT:-8025}; \
	URL="http://localhost:$${PORT}"; \
	echo "Mailpit UI disponible en: $${URL} (SMTP en localhost:$${MAILPIT_SMTP_PORT:-1025})"; \
	if command -v xdg-open >/dev/null 2>&1 && [ -n "$${DISPLAY:-$${WAYLAND_DISPLAY:-}}" ]; then \
		xdg-open "$${URL}" >/dev/null 2>&1 & \
	elif command -v open >/dev/null 2>&1; then \
		open "$${URL}" >/dev/null 2>&1 & \
	fi
