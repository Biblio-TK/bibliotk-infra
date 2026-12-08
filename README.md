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

> **Nota:** Los repositorios `../bibliotk-backend` y `../bibliotk-frontend` ya incluyen sus propios `Dockerfile` multi-stage de producción (y en desarrollo también existen las plantillas de respaldo en [`docker/Dockerfile.backend.dev`](docker/Dockerfile.backend.dev) y [`docker/Dockerfile.frontend.dev`](docker/Dockerfile.frontend.dev)).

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
│   │   ├── V4__offline_sync_indexes.sql             # Índices en cola_sincronizacion_offline
│   │   ├── V5__add_mfa.sql                          # Tablas MFA (TOTP, respaldo, pruebas step-up)
│   │   ├── V6__libros_costo_estimado.sql            # Columna costo_estimado en libros
│   │   ├── V7__solicitudes_autoprestamo.sql         # Tablas de solicitudes de autopréstamo
│   │   ├── V8__update_max_renovaciones_default.sql  # Límite max_renovaciones por defecto a 1
│   │   └── V9__password_reset.sql                   # Tokens de recuperación y password_actualizado_en
│   └── seeds/
│       └── R__seed_dev_data.sql      # Datos semilla repetibles e idempotentes
├── docker/
│   ├── Dockerfile.backend.dev        # Dockerfile de respaldo para ../bibliotk-backend
│   ├── Dockerfile.frontend.dev       # Dockerfile de respaldo para ../bibliotk-frontend
│   ├── Dockerfile.backup             # Contenedor cron PostgreSQL 16 para respaldos automatizados
│   └── backup-entrypoint.sh          # Entrypoint cron (retención + cifrado opcional)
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
├── .env.prod.example
├── .gitignore
├── AGENTS.md                         # Reglas de gobernanza para IA y desarrolladores
├── docker-compose.yml                # Orquestación de desarrollo multi-perfil
├── docker-compose.prod.yml           # Orquestación standalone de producción (redes segmentadas)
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
| `make up-db` | Levanta **PostgreSQL 16** (`db`), **MinIO** (`minio`), **Mailpit** (`mailpit`), ejecuta **Flyway** (`V1`..`V9` + `R__`), inicializa el bucket y levanta **Adminer**. |
| `make mailpit` | Muestra la URL de la bandeja web de **Mailpit** (`http://localhost:8025`) y la abre en el navegador si hay entorno gráfico. |
| `make up-full` | Levanta todos los servicios del ecosistema en desarrollo (`db`, `flyway`, `minio`, `adminer`, `backend`, `frontend`, `nginx`) con `--profile full`. |
| `make up-prod` | Compila y levanta el stack standalone de producción usando [`.env.prod.example`](.env.prod.example) (copiado a `.env.prod`) y [`docker-compose.prod.yml`](docker-compose.prod.yml). |
| `make down-prod` | Detiene y elimina los contenedores del stack de producción. |
| `make logs-prod` | Muestra logs en tiempo real del stack de producción. |
| `make config-prod` | Valida que las variables obligatorias de `.env.prod` y `docker-compose.prod.yml` estén completas. |
| `make gen-ssl` | Genera una CA local y certificado SSL/TLS SAN en `nginx/certs/` para pruebas o despliegue LAN (ver [`nginx/SSL_SETUP.md`](nginx/SSL_SETUP.md)). |
| `make migrate` | Ejecuta `docker compose run --rm flyway migrate` para aplicar nuevas migraciones (`V2__` ... `V9__`) o cambios en seeds (`R__`). |
| `make reset-db` | Destruye los volúmenes (`docker compose down -v`) y reconstruye la base de datos limpia desde `V1__initial_schema.sql`. |
| `make logs` | Muestra los logs en tiempo real de todos los contenedores. |
| `make down` | Detiene y apaga todos los contenedores activos. |
| `make backup` | Ejecuta un respaldo comprimido (`pg_dump -Fc`, cifrado opcional AES-256) hacia `./backups/daily/`. |
| `make backup-weekly` | Ejecuta respaldo diario y genera copia semanal en `./backups/weekly/`. |
| `make restore FILE=ruta [FORCE=1]` | Valida integridad/descifrado, crea respaldo preventivo y restaura `.dump`, `.sql.gz`, `.sql` o `.enc`. |

---

## Accesos y Puertos por Defecto (Desarrollo)

> [!IMPORTANT]
> En **producción** ([`docker-compose.prod.yml`](docker-compose.prod.yml)) no se levanta Adminer, Flyway ejecuta **exclusivamente** `database/migrations/` (sin `database/seeds/`), no se exponen puertos internos (`5432`, `3000`, `9000`, `9001`) y las redes están segmentadas (`public-net` para `nginx`/`frontend` y `internal-net` aislada para `db`/`flyway`/`db-backup`, sin acceso directo de `nginx`/`frontend` hacia PostgreSQL). Copie `.env.prod.example` a `.env.prod` y genere contraseñas fuertes antes de ejecutar `make up-prod`.

| Servicio | URL / Puerto | Credenciales / Notas |
| :--- | :--- | :--- |
| **PostgreSQL 16 (`db`)** | `localhost:5432` | **Servidor:** `db` (interno) / `localhost` (host)<br>**Usuario:** `admin`<br>**Contraseña:** `admin123`<br>**Base de datos:** `app_db` |
| **Adminer (Gestor Web BD)** | [http://localhost:8080](http://localhost:8080) | **Sistema:** `PostgreSQL`<br>**Servidor:** `db`<br>**Usuario:** `admin`<br>**Contraseña:** `admin123`<br>**Base de datos:** `app_db` |
| **Nginx Reverse Proxy** | [http://localhost:80](http://localhost:80) | Enruta `/` -> Frontend, `/api/` -> Backend, `/uploads/` -> MinIO, `/docs` -> Scalar/Swagger |
| **MinIO API / Consola S3** | `localhost:9000` / [http://localhost:9001](http://localhost:9001) | **Usuario:** `bibliotk`<br>**Contraseña:** `bibliotk123456`<br>**Bucket:** `bibliotk-uploads` |
| **Mailpit (SMTP / Bandeja Web)** | `localhost:1025` / [http://localhost:8025](http://localhost:8025) | **Host interno:** `mailpit`<br>**Puerto SMTP:** `1025` (`SMTP_SECURE=false`, sin autenticación) |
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

---

## Política de Respaldos Automatizados y Restauración (Riesgos #9 y #12)

El archivo [`docker-compose.prod.yml`](docker-compose.prod.yml) incorpora el servicio dedicado **`db-backup`** (`postgres:16-alpine` + `crond`), montando `./backups:/backups` y ejecutando [`scripts/backup-db.sh`](scripts/backup-db.sh) de forma periódica (por defecto todos los días a las `02:00`, configurable vía `BACKUP_CRON`).

- **Compresión e integridad:** los respaldos se generan en formato binario comprimido `pg_dump -Fc -Z 6` (`.dump`) y se validan automáticamente con `pg_restore --list` antes de confirmar su escritura.
- **Retención GFS:** conserva los últimos `BACKUP_RETENTION_DAILY` (`7`) respaldos en `./backups/daily/` y copia cada domingo (`BACKUP_WEEKLY_DAY=7`) hacia `./backups/weekly/` conservando los últimos `BACKUP_RETENTION_WEEKLY` (`4`).
- **Cifrado en reposo (Riesgo #12):** define `BACKUP_ENCRYPTION_KEY` en `.env` (o `BACKUP_ENCRYPTION_KEY_FILE` apuntando a un archivo con permisos `600`) para cifrar automáticamente cada respaldo con **OpenSSL `AES-256-CBC` + `PBKDF2` + `salt`** (extensión `.dump.enc`).
- **Restauración segura ([`scripts/restore-db.sh`](scripts/restore-db.sh)):**
  ```bash
  # Restauración interactiva (exige escribir 'SI' y genera backup previo en ./backups/pre-restore/)
  make restore FILE=backups/daily/backup_app_db_20261202_020000.dump.enc

  # Restauración no interactiva
  make restore FILE=backups/daily/backup_app_db_20261202_020000.dump.enc FORCE=1
  ```
  Soporta formatos `.dump`, `.sql.gz`, `.sql` y sus variantes `.enc`. Antes de modificar PostgreSQL, verifica el descifrado y la estructura del archivo, y guarda un respaldo preventivo automático en `./backups/pre-restore/` para permitir rollback inmediato.

---

## MFA: clave de cifrado y respaldos

`V5__add_mfa.sql` crea las tablas `mfa_*`. Los secretos TOTP se guardan **cifrados** (AES-256-GCM); la clave (`MFA_ENCRYPTION_KEY`) vive solo en el `.env`/`.env.prod` y **no** forma parte de los dumps de `backups/`. Resguárdala por separado: sin ella, los secretos de un backup restaurado son inservibles y habrá que reiniciar el MFA con `npm run mfa:reset` (backend).

---

## Correo Electrónico (Mailpit en desarrollo y SMTP en producción)

La recuperación de contraseña (`V9__password_reset.sql`) envía enlaces temporales a través de SMTP configurable por entorno:

- **Desarrollo local (`Mailpit`):** se levanta automáticamente con `make up-db` (o `docker compose up -d mailpit`). El backend se conecta por defecto a `SMTP_HOST=mailpit` y `SMTP_PORT=1025` (`SMTP_SECURE=false`, sin usuario ni contraseña). Todos los correos salientes quedan capturados en [http://localhost:8025](http://localhost:8025) (atajo `make mailpit`).
- **Producción (`.env.prod`):** copia [`.env.prod.example`](.env.prod.example) y configura un proveedor SMTP transaccional real (por ejemplo **Mailtrap Email Sending**, **Brevo**, **Resend**, **Amazon SES** o **Google Workspace**):
  - `SMTP_HOST` y `FRONTEND_URL` son **obligatorias** en [`docker-compose.prod.yml`](docker-compose.prod.yml).
  - **Puerto `587` (STARTTLS):** usa `SMTP_PORT=587` y `SMTP_SECURE=false` (el cliente negocia TLS vía STARTTLS).
  - **Puerto `465` (TLS implícito):** usa `SMTP_PORT=465` y `SMTP_SECURE=true`.
  - **Puerto `2525`:** alternativa recomendada en proveedores como Mailtrap/Brevo/Resend si el VPS bloquea tráfico SMTP saliente en los puertos 25 o 587 (`SMTP_SECURE=false`).
  - Define `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` y `PASSWORD_RESET_TTL_MINUTES` (por defecto `30`). **Nunca versiones credenciales SMTP reales en Git** y asegúrate de actualizar `.env.prod` en el servidor antes de desplegar.
