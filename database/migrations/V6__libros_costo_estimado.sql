-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V6__libros_costo_estimado.sql
-- Descripción: Mueve la captura canónica de costo_estimado a nivel de ficha
--              bibliográfica (libros) con cota [$0.00, $50,000.00], realiza
--              backfill desde ejemplares y optimiza consultas de ubicaciones.
--              Mantiene ejemplares.costo_estimado nullable por compatibilidad.
-- =============================================================================

ALTER TABLE libros
    ADD COLUMN IF NOT EXISTS costo_estimado DECIMAL(10, 2);

-- Backfill idempotente desde ejemplares para libros existentes sin costo registrado
UPDATE libros l
SET costo_estimado = sub.max_costo
FROM (
    SELECT
        libro_id,
        LEAST(MAX(costo_estimado), 50000.00) AS max_costo
    FROM ejemplares
    WHERE costo_estimado IS NOT NULL
      AND costo_estimado >= 0
    GROUP BY libro_id
) sub
WHERE l.id = sub.libro_id
  AND l.costo_estimado IS NULL;

ALTER TABLE libros
    DROP CONSTRAINT IF EXISTS chk_libros_costo_estimado_rango;

ALTER TABLE libros
    ADD CONSTRAINT chk_libros_costo_estimado_rango
    CHECK (costo_estimado IS NULL OR (costo_estimado >= 0 AND costo_estimado <= 50000));

CREATE INDEX IF NOT EXISTS idx_ejemplares_ubicacion_completa
    ON ejemplares (pasillo, estante, nivel_repisa);

COMMENT ON COLUMN libros.costo_estimado IS
    'Costo estimado de reposición por libro ($0.00 a $50,000.00 MXN).';
