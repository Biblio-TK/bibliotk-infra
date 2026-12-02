# Biblio-TK - Infraestructura, Base de Datos y Orquestación (`bibliotk-infra`)

Repositorio oficial de infraestructura para el **Sistema Integral de Gestión Bibliotecaria (Biblio-TK)**. Orquesta el ecosistema completo mediante **Docker Compose**, gestión de esquemas SQL con **Flyway** (enfoque híbrido sobre **PostgreSQL 16**), **Nginx** como Reverse Proxy y herramientas de operación/respaldo.

---

## Estructura de Repositorios

Se asume que los tres repositorios de la organización están clonados al mismo nivel:

```text
workspace/
├── bibliotk-backend/   # API RESTful NestJS + OpenAPI/Scalar
├── bibliotk-frontend/  # Aplicación Web / PWA en Angular
└── bibliotk-infra/     # (Este repositorio) Docker Compose, Flyway, Nginx, CI/CD
```

> **Nota:** Si los repositorios `../bibliotk-backend` o `../bibliotk-frontend` aún no cuentan con su propio `Dockerfile`, puedes copiar las plantillas de respaldo incluidas en [`docker/Dockerfile.backend.dev`](docker/Dockerfile.backend.dev) y [`docker/Dockerfile.frontend.dev`](docker/Dockerfile.frontend.dev).

---

## Arquitectura del Repositorio

```text
.
├── .github/
│   ├── workflows/ci-develop.yml      # Pipeline CI: Compose, Nginx y migración real Flyway
│   ├── CODEOWNERS                    # Propietarios de código y revisión obligatoria
│   └── pull_request_template.md      # Plantilla de Pull Request
├── backups/                          # Carpeta destino para dumps .sql (ignorados en Git)
├── database/
│   ├── docs/
│   │   └── schema-diagram.md         # Diagrama Entidad-Relación vivo (Mermaid erDiagram)
│   ├── init/
│   │   └── 01-extensions.sql         # Extensiones base PostgreSQL (pgcrypto, pg_trgm)
│   ├── migrations/
│   │   ├── V1__initial_schema.sql                   # Esquema base inmutable de Biblio-TK
│   │   ├── V2__optimize_catalog_indexes.sql         # Índices pg_trgm y B-Tree para catálogo
│   │   ├── V3__add_usuarios_consentimiento_datos.sql # Columnas de consentimiento legal (usuarios)
│   │   └── V4__offline_sync_indexes.sql             # Índices en cola_sincronizacion_offline
│   └── seeds/
│       └── R__seed_dev_data.sql      # Datos semilla repetibles e idempotentes
├── docker/
│   ├── Dockerfile.backend.dev        # Dockerfile de respaldo para ../bibliotk-backend
│   ├── Dockerfile.frontend.dev       # Dockerfile de respaldo para ../bibliotk-frontend
│   └── Dockerfile.nginx.prod         # Build multi-stage Angular SPA/PWA + Nginx
├── nginx/
│   ├── certs/                        # Certificados SSL/TLS locales (ignorados en Git)
│   ├── snippets/                     # Cabeceras de seguridad HTTP (HSTS, CSP, Permissions-Policy)
│   ├── SSL_SETUP.md                  # Guía HTTPS (Let's Encrypt / CA local Rocky Linux y móviles)
│   ├── default.conf                  # Reverse Proxy desarrollo (/, /api/, /uploads/, /docs)
│   └── prod.conf                     # Nginx producción HTTPS SPA/PWA (TLS 1.2/1.3, caché ngsw, /uploads/)
├── scripts/
│   ├── backup-db.sh                  # Exportación de dumps PostgreSQL (pg_dump)
│   ├── generate-ssl-certs.sh         # Generador de CA local y certificado SSL SAN para pruebas/LAN
│   └── restore-db.sh                 # Restauración de dumps PostgreSQL (psql)
├── .editorconfig
├── .env.example
├── .gitignore
├── AGENTS.md                         # Reglas de gobernanza para IA y desarrolladores
├── docker-compose.yml                # Orquestación multi-perfil
└── Makefile                          # Comandos rápidos de operación
```

---

## Inicio Rápido y Comandos (`Makefile`)

1. Si acabas de clonar el repositorio, asegúrate de tener el archivo `.env` (puedes copiarlo desde `.env.example`):
   ```bash
   cp .env.example .env
   ```

2. Utiliza los comandos automatizados de `Makefile`:

| Comando | Descripción |
| :--- | :--- |
| `make up-db` | Levanta **PostgreSQL 16** (`db`), **MinIO** (`minio`), ejecuta **Flyway** (`V1`..`V4` + `R__`), inicializa el bucket y levanta **Adminer**. |
| `make up-full` | Levanta todos los servicios del ecosistema en desarrollo (`db`, `flyway`, `minio`, `adminer`, `backend`, `frontend`, `nginx`) con `--profile full`. |
| `make up-prod` | Compila y levanta el stack de producción usando `docker-compose.prod.yml` y `nginx/prod.conf` (HTTPS/SSL + SPA/PWA estática). |
| `make gen-ssl` | Genera una CA local y certificado SSL/TLS SAN en `nginx/certs/` para pruebas o despliegue LAN (ver [`nginx/SSL_SETUP.md`](nginx/SSL_SETUP.md)). |
| `make migrate` | Ejecuta `docker compose run --rm flyway migrate` para aplicar nuevas migraciones (`V2__`, `V3__`, `V4__`) o cambios en seeds (`R__`). |
| `make reset-db` | Destruye los volúmenes (`docker compose down -v`) y reconstruye la base de datos limpia desde `V1__initial_schema.sql`. |
| `make logs` | Muestra los logs en tiempo real de todos los contenedores. |
| `make down` | Detiene y apaga todos los contenedores activos. |
| `make backup` | Exporta un respaldo `.sql` de la base de datos hacia `./backups/`. |
| `make restore FILE=backups/archivo.sql` | Restaura un respaldo `.sql` en el contenedor `db`. |

---

## Accesos y Puertos por Defecto

| Servicio | URL / Puerto | Credenciales / Notas |
| :--- | :--- | :--- |
| **PostgreSQL 16 (`db`)** | `localhost:5432` | **Servidor:** `db` (interno) / `localhost` (host)<br>**Usuario:** `admin`<br>**Contraseña:** `admin123`<br>**Base de datos:** `app_db` |
| **Adminer (Gestor Web BD)** | [http://localhost:8080](http://localhost:8080) | **Sistema:** `PostgreSQL`<br>**Servidor:** `db`<br>**Usuario:** `admin`<br>**Contraseña:** `admin123`<br>**Base de datos:** `app_db` |
| **Nginx Reverse Proxy** | [http://localhost:80](http://localhost:80) | Enruta `/` -> Frontend, `/api/` -> Backend, `/uploads/` -> MinIO, `/docs` -> Scalar/Swagger |
| **MinIO API / Consola S3** | `localhost:9000` / [http://localhost:9001](http://localhost:9001) | **Usuario:** `bibliotk`<br>**Contraseña:** `bibliotk123456`<br>**Bucket:** `bibliotk-uploads` |
| **Backend API (Directo)** | [http://localhost:3000](http://localhost:3000) | Documentación OpenAPI en [http://localhost:80/docs](http://localhost:80/docs) |
| **Frontend Angular (Directo)** | [http://localhost:4200](http://localhost:4200) | Con soporte Live Reload vía WebSockets |

---

## Flujo de Trabajo para Cambios al Esquema SQL (Flyway)

1. **Nunca modifiques `V1__initial_schema.sql`** (ni ninguna migración `V*` que ya haya sido integrada a `develop`).
2. Para agregar una tabla, columna, índice o restricción, crea un nuevo archivo en `database/migrations/` con el prefijo incremental `V<numero>__<descripcion>.sql` (observa el **doble guion bajo** `__`):
   ```text
   database/migrations/V2__agregar_tabla_reservas.sql
   ```
3. Si necesitas agregar nuevos datos de prueba o catálogos iniciales, edita `database/seeds/R__seed_dev_data.sql` asegurándote de usar cláusulas idempotentes (`ON CONFLICT DO NOTHING`).
4. Aplica y prueba tu migración ejecutando:
   ```bash
   make migrate
   # O para verificar la reconstrucción completa desde cero:
   make reset-db
   ```
5. Actualiza el diagrama Entidad-Relación en [`database/docs/schema-diagram.md`](database/docs/schema-diagram.md) antes de abrir tu Pull Request.
