# Changelog

Todos los cambios relevantes de `bibliotk-infra` se registran en este archivo.

El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y el proyecto usa [Versionado Semántico](https://semver.org/lang/es/).

## [1.0.0] - 2026-12-08

Primera versión de producción de la infraestructura de Biblio-TK: Docker Compose, PostgreSQL 16 con Flyway, MinIO, Nginx y despliegue en VPS. Acompaña a `bibliotk-backend` y `bibliotk-frontend` `v1.0.0`.

### Added

- **Migraciones Flyway `V1..V11`** y seed de desarrollo repetible (`R__seed_dev_data.sql`):
  - `V2` índices `pg_trgm` para el catálogo público (#1).
  - `V3` consentimiento de datos personales (#10) y `V4` índices para la sincronización offline (#8).
  - `V5` MFA: TOTP, códigos de respaldo y pruebas consumidas (#16).
  - `V6` costo estimado por libro e índice de ubicaciones (#21).
  - `V7` solicitudes de autopréstamo pendientes (#22).
  - `V8` `MAX_RENOVACIONES` por defecto en 1 (#23).
  - `V9` tokens de recuperación de contraseña (#25).
  - `V10` `sesiones_usuario` y `V11` preguntas de seguridad (#28).
- **Entorno de desarrollo:** `docker-compose.yml` con PostgreSQL, Flyway, MinIO, Adminer y Mailpit como SMTP local (#8, #25).
- **Producción:** `docker-compose.prod.yml` con redes segmentadas, límites de recursos y healthchecks; Nginx con HTTPS/TLS, cabeceras de seguridad, CSP compatible con reCAPTCHA y *rate limiting* por zona (#9, #12, #14).
- **Respaldos:** copias periódicas de PostgreSQL con compresión, cifrado y retención, y scripts `backup-db.sh` y `restore-db.sh` (#11).
- **Despliegue:** `scripts/deploy-vps.sh` con imágenes de GHCR, bloqueo con `flock`, orden infra → backend → frontend, espera de healthchecks y rollback automático; CD desde `develop` (#17, #18).
- **VPS compartida:** Nginx con bind a loopback y `real_ip` detrás del proxy del host (#19).
- **Proceso:** code owners y checklist de PR (#27).

[1.0.0]: https://github.com/Biblio-TK/bibliotk-infra/releases/tag/v1.0.0
