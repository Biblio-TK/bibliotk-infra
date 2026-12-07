-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V7__solicitudes_autoprestamo.sql
-- Descripción: Flujo de solicitudes de autopréstamo pendientes con autorización
--              obligatoria de bibliotecario en mostrador antes de generar
--              préstamos activos y marcar ejemplares como PRESTADO.
-- =============================================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_type
        WHERE typname = 'estado_solicitud_autoprestamo'
    ) THEN
        CREATE TYPE estado_solicitud_autoprestamo AS ENUM (
            'PENDIENTE',
            'AUTORIZADA',
            'CANCELADA',
            'EXPIRADA'
        );
    END IF;
END$$;

CREATE TABLE IF NOT EXISTS solicitudes_autoprestamo (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    folio VARCHAR(32) NOT NULL UNIQUE,
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE RESTRICT,
    bibliotecario_autorizador_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    estado estado_solicitud_autoprestamo NOT NULL DEFAULT 'PENDIENTE',
    expira_en TIMESTAMPTZ NOT NULL,
    autorizada_en TIMESTAMPTZ,
    cancelada_en TIMESTAMPTZ,
    motivo_cancelacion TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_solicitudes_autoprestamo_updated_at ON solicitudes_autoprestamo;
CREATE TRIGGER trg_solicitudes_autoprestamo_updated_at
BEFORE UPDATE ON solicitudes_autoprestamo
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

CREATE INDEX IF NOT EXISTS idx_solicitudes_autoprestamo_estado_expira
    ON solicitudes_autoprestamo (estado, expira_en);

CREATE INDEX IF NOT EXISTS idx_solicitudes_autoprestamo_usuario_estado
    ON solicitudes_autoprestamo (usuario_id, estado);

CREATE INDEX IF NOT EXISTS idx_solicitudes_autoprestamo_created_at
    ON solicitudes_autoprestamo (created_at DESC);

CREATE TABLE IF NOT EXISTS solicitudes_autoprestamo_ejemplares (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    solicitud_id UUID NOT NULL REFERENCES solicitudes_autoprestamo(id) ON DELETE CASCADE,
    ejemplar_id UUID NOT NULL REFERENCES ejemplares(id) ON DELETE RESTRICT,
    autorizado BOOLEAN NOT NULL DEFAULT FALSE,
    prestamo_id UUID REFERENCES prestamos(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_solicitud_autoprestamo_ejemplar UNIQUE (solicitud_id, ejemplar_id)
);

CREATE INDEX IF NOT EXISTS idx_solicitudes_autoprestamo_ejemplares_solicitud
    ON solicitudes_autoprestamo_ejemplares (solicitud_id);

CREATE INDEX IF NOT EXISTS idx_solicitudes_autoprestamo_ejemplares_ejemplar
    ON solicitudes_autoprestamo_ejemplares (ejemplar_id);

COMMENT ON TABLE solicitudes_autoprestamo IS
    'Solicitudes de autopréstamo generadas en kiosco/portal en espera de autorización en mostrador.';
COMMENT ON TABLE solicitudes_autoprestamo_ejemplares IS
    'Detalle de ejemplares solicitados en una solicitud de autopréstamo y su vínculo opcional al préstamo generado.';
