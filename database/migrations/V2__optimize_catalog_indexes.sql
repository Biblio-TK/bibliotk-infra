-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V2__optimize_catalog_indexes.sql
-- Descripción: Optimización de índices GIN (pg_trgm) y B-Tree para el Catálogo
--              Público, búsqueda parcial (ILIKE) y ubicación topográfica (RF-11/RF-12)
-- =============================================================================

-- Garantizar que la extensión pg_trgm esté habilitada de forma idempotente
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- 1. Índices GIN (pg_trgm) faltantes para búsquedas parciales (ILIKE '%texto%')
--    Sin estos índices en subtitulo e isbn, el OR de CatalogoRepository fuerza Seq Scan en libros.
CREATE INDEX IF NOT EXISTS idx_libros_subtitulo_trgm
    ON libros USING gin (subtitulo gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_libros_isbn_trgm
    ON libros USING gin (isbn gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_libros_editorial_trgm
    ON libros USING gin (editorial gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_categorias_nombre_trgm
    ON categorias USING gin (nombre gin_trgm_ops);

-- 2. Índices B-Tree relacionales y de filtros por facetas del catálogo
CREATE INDEX IF NOT EXISTS idx_libros_autores_autor_id
    ON libros_autores (autor_id, libro_id);

CREATE INDEX IF NOT EXISTS idx_libros_categoria_formato
    ON libros (categoria_id, formato);

-- 3. Índices de ubicación topográfica (pasillo, estante) y disponibilidad inmediata (RF-12)
CREATE INDEX IF NOT EXISTS idx_ejemplares_ubicacion
    ON ejemplares (pasillo, estante);

CREATE INDEX IF NOT EXISTS idx_ejemplares_disponibles_libro
    ON ejemplares (libro_id)
    WHERE estado = 'DISPONIBLE';
