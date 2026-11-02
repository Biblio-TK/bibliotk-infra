#!/bin/sh
set -e

echo "====================================================================="
echo "  Inicializando base de datos Biblio-TK (PostgreSQL 16)"
echo "====================================================================="

# 1. Extensiones
if [ -d "/docker-entrypoint-initdb.d/sql/init" ]; then
    for f in /docker-entrypoint-initdb.d/sql/init/*.sql; do
        if [ -f "$f" ]; then
            echo "-> Aplicando extensión: $f"
            psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f "$f"
        fi
    done
fi

# 2. Migraciones ordenadas por versión
if [ -d "/docker-entrypoint-initdb.d/sql/migrations" ]; then
    for f in $(ls /docker-entrypoint-initdb.d/sql/migrations/*.sql 2>/dev/null | sort -V); do
        if [ -f "$f" ]; then
            echo "-> Aplicando migración: $f"
            psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f "$f"
        fi
    done
fi

# 3. Datos Semilla (Seeds)
if [ -d "/docker-entrypoint-initdb.d/sql/seeds" ]; then
    for f in /docker-entrypoint-initdb.d/sql/seeds/*.sql; do
        if [ -f "$f" ]; then
            echo "-> Aplicando seed: $f"
            psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f "$f"
        fi
    done
fi

echo "====================================================================="
echo "  Base de datos Biblio-TK inicializada exitosamente."
echo "====================================================================="
