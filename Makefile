# =============================================================================
# Makefile de Automatización de Infraestructura - Biblio-TK
# =============================================================================

.PHONY: help up-db up-full migrate reset-db logs down backup restore

.DEFAULT_GOAL := help

help: ## Muestra esta ayuda con los comandos disponibles
	@echo "====================================================================="
	@echo "  Biblio-TK Infraestructura - Comandos Disponibles"
	@echo "====================================================================="
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

up-db: ## Levanta PostgreSQL (db), ejecuta migraciones Flyway y levanta Adminer
	docker compose up -d db adminer
	docker compose run --rm flyway migrate

up-full: ## Levanta todos los servicios del ecosistema (BD, Flyway, Adminer, Backend, Frontend, Nginx)
	docker compose --profile full up -d --build

migrate: ## Ejecuta Flyway para aplicar nuevas migraciones V2__, V3__ o seeds R__
	docker compose run --rm flyway migrate

reset-db: ## Destruye volúmenes y reconstruye la BD limpia desde V1__initial_schema.sql
	docker compose --profile full down -v --remove-orphans
	$(MAKE) up-db

logs: ## Muestra logs en tiempo real de los contenedores activos
	docker compose --profile full logs -f

down: ## Detiene y elimina los contenedores activos
	docker compose --profile full down --remove-orphans

backup: ## Exporta un dump .sql de la base de datos en ./backups/
	./scripts/backup-db.sh

restore: ## Restaura un dump .sql (Uso: make restore FILE=backups/archivo.sql)
	./scripts/restore-db.sh $(FILE)
