-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V9__password_reset.sql
-- Descripción: Soporte para recuperación de contraseña mediante tokens de un
--              solo uso (hash SHA-256) e invalidación de sesiones previas al
--              actualizar la contraseña.
-- =============================================================================

ALTER TABLE usuarios
    ADD COLUMN IF NOT EXISTS password_actualizado_en TIMESTAMPTZ NULL;

CREATE TABLE IF NOT EXISTS tokens_recuperacion_password (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    expira_en TIMESTAMPTZ NOT NULL,
    usado_en TIMESTAMPTZ NULL,
    ip_solicitud VARCHAR(45) NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_tokens_recuperacion_password_usuario_id
    ON tokens_recuperacion_password (usuario_id);

CREATE INDEX IF NOT EXISTS idx_tokens_recuperacion_password_expira_en
    ON tokens_recuperacion_password (expira_en);

COMMENT ON COLUMN usuarios.password_actualizado_en IS
    'Marca temporal del último cambio o restablecimiento de contraseña; invalida JWT emitidos antes de este instante.';
COMMENT ON TABLE tokens_recuperacion_password IS
    'Tokens temporales de un solo uso para recuperación de contraseña. Nunca almacena el token en claro.';
COMMENT ON COLUMN tokens_recuperacion_password.token_hash IS
    'Hash SHA-256 hexadecimal del token de recuperación enviado por correo.';
COMMENT ON COLUMN tokens_recuperacion_password.usado_en IS
    'Instante en que el token fue consumido o invalidado por una nueva solicitud.';
