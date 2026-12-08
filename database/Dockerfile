# =============================================================================
# Dockerfile autónomo para la Base de Datos Biblio-TK (PostgreSQL 16)
# =============================================================================
FROM postgres:16-alpine

LABEL maintainer="Biblio-TK Team"
LABEL description="Contenedor autónomo de PostgreSQL 16 con extensiones, esquema y semillas de Biblio-TK"

# Variables de entorno por defecto
ENV POSTGRES_DB=app_db \
    POSTGRES_USER=admin \
    POSTGRES_PASSWORD=admin123

# Copiar scripts SQL estructurados
COPY init/ /docker-entrypoint-initdb.d/sql/init/
COPY migrations/ /docker-entrypoint-initdb.d/sql/migrations/
COPY seeds/ /docker-entrypoint-initdb.d/sql/seeds/

# Script de inicialización que orquesta la ejecución en orden
COPY entrypoint-init.sh /docker-entrypoint-initdb.d/01-entrypoint-init.sh
RUN chmod +x /docker-entrypoint-initdb.d/01-entrypoint-init.sh

# Puerto estándar de PostgreSQL
EXPOSE 5432

# Healthcheck nativo para verificar disponibilidad de PostgreSQL
HEALTHCHECK --interval=5s --timeout=5s --retries=10 --start-period=5s \
    CMD pg_isready -U "${POSTGRES_USER}" -d "${POSTGRES_DB}"
