-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V3__add_usuarios_consentimiento_datos.sql
-- Descripción: Agrega columnas de consentimiento legal de datos personales y
--              autorización de uso de fotografía en credencial digital (Sección 16.5)
-- =============================================================================

ALTER TABLE usuarios
    ADD COLUMN IF NOT EXISTS acepto_terminos BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS fecha_consentimiento_datos TIMESTAMPTZ;

COMMENT ON COLUMN usuarios.acepto_terminos IS
    'Indica si el usuario otorgó conformidad explícita con el aviso de privacidad y uso de fotografía en credencial digital (Sección 16.5).';
COMMENT ON COLUMN usuarios.fecha_consentimiento_datos IS
    'Marca temporal UTC en la que el usuario registró su consentimiento legal de protección de datos.';
