# AGENTS.md - Reglas de Gobernanza e Infraestructura para Asistentes de IA y Desarrolladores

Este repositorio (`bibliotk-infra`) centraliza la orquestación con Docker Compose, el proxy inverso Nginx y la gestión del ciclo de vida de la base de datos PostgreSQL 16 mediante **Flyway**.

Cualquier agente de IA o desarrollador que interactúe con este repositorio debe cumplir **estrictamente** las siguientes reglas obligatorias:

---

## 1. Inmutabilidad de `V1__initial_schema.sql`
- El archivo [`database/migrations/V1__initial_schema.sql`](database/migrations/V1__initial_schema.sql) representa la línea base oficial del esquema de **Biblio-TK**.
- **PROHIBIDO modificar `V1__initial_schema.sql`** una vez integrado en la rama `develop` o `main`, ya que Flyway calcula y valida el *checksum* criptográfico de cada migración aplicada.
- Cualquier cambio al esquema (agregar columnas, nuevas tablas, índices, vistas o triggers) requiere obligatoriamente crear un **archivo nuevo incremental** siguiendo la nomenclatura estricta de Flyway (con doble guion bajo `__`):
  - `database/migrations/V2__descripcion_cambio.sql`
  - `database/migrations/V3__agregar_indice_prestamos.sql`
- Las migraciones versionadas (`V*`) tampoco deben incluir sentencias `CREATE DATABASE`, `\c`, `USE`, `BEGIN;`/`COMMIT;` explícitos ni `OWNER TO` atados a usuarios locales.

---

## 2. Idempotencia Estricta en Seeds (`R__seed_dev_data.sql`)
- Los datos iniciales de desarrollo y catálogos viven en [`database/seeds/R__seed_dev_data.sql`](database/seeds/R__seed_dev_data.sql).
- En Flyway, los archivos con prefijo `R__` (*Repeatable Migrations*) se vuelven a ejecutar automáticamente cada vez que cambia su contenido.
- Por lo tanto, **toda sentencia `INSERT` en `R__seed_dev_data.sql` debe ser 100% idempotente** y no arrojar errores de llaves duplicadas (`ON CONFLICT (...) DO NOTHING`, `ON CONFLICT (...) DO UPDATE`, o `WHERE NOT EXISTS (...)`).

---

## 3. Sincronización Documental Obligatoria
- Cada vez que se cree una nueva migración versionada (`V2__...`, `V3__...`) que altere tablas, columnas o relaciones, es **obligatorio** actualizar en el mismo commit/PR el diagrama Entidad-Relación en [`database/docs/schema-diagram.md`](database/docs/schema-diagram.md) utilizando sintaxis `erDiagram` de Mermaid.js.

---

## 4. Verificación Previa a Pull Requests (Self-Check)
Antes de abrir un Pull Request hacia `develop` o `main`, verifica localmente:
1. Sintaxis de Docker Compose:
   ```bash
   docker compose --profile full config -q
   ```
2. Sintaxis de Nginx:
   ```bash
   docker run --rm -v $(pwd)/nginx/default.conf:/etc/nginx/conf.d/default.conf:ro nginx:alpine nginx -t
   ```
3. Ejecución limpia de migraciones Flyway desde cero:
   ```bash
   make reset-db
   ```
