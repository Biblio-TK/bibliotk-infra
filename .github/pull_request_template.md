## Descripción del Cambio

Describe brevemente los cambios de infraestructura, configuración de red o migraciones SQL incluidos en este Pull Request.

## Tipo de Cambio

- [ ] Nueva migración SQL incremental (`database/migrations/V*__*.sql`)
- [ ] Actualización de datos semilla (`database/seeds/R__seed_dev_data.sql`)
- [ ] Configuración de Docker Compose / Contenedores (`docker-compose.yml`)
- [ ] Reglas de enrutamiento en Nginx (`nginx/default.conf`)
- [ ] Scripts de mantenimiento o CI/CD (`scripts/`, `Makefile`, `.github/`)
- [ ] Documentación (`README.md`, `AGENTS.md`, `database/docs/schema-diagram.md`)

## Lista de Verificación (Checklist Obligatorio)

- [ ] **Inmutabilidad de `V1`:** No se modificó `V1__initial_schema.sql` ni migraciones previas ya fusionadas en `develop`.
- [ ] **Idempotencia en Seeds:** Los cambios en `R__seed_dev_data.sql` utilizan `ON CONFLICT DO NOTHING` o `WHERE NOT EXISTS`.
- [ ] **Sincronización Documental:** Si se agregaron/modificaron tablas o relaciones, se actualizó `database/docs/schema-diagram.md`.
- [ ] **Verificación Local:**
  - [ ] `docker compose --profile full config -q` ejecutado sin errores.
  - [ ] `make reset-db` aplicó todas las migraciones y seeds de Flyway exitosamente.
