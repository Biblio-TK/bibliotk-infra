-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V5__add_mfa.sql
-- Descripción: Autenticación multifactor (TOTP) para personal y verificación
--              "step-up" de acciones delicadas. Migración aditiva: no modifica
--              la tabla usuarios; la ausencia de fila en mfa_credenciales
--              significa "usuario no enrolado".
-- =============================================================================

CREATE TABLE IF NOT EXISTS mfa_credenciales (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID NOT NULL UNIQUE REFERENCES usuarios(id) ON DELETE CASCADE,
    secreto_cifrado TEXT NOT NULL,
    habilitado BOOLEAN NOT NULL DEFAULT FALSE,
    ultimo_paso_totp BIGINT,
    intentos_fallidos INTEGER NOT NULL DEFAULT 0,
    bloqueado_hasta TIMESTAMPTZ,
    fecha_activacion TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_mfa_intentos_fallidos CHECK (intentos_fallidos >= 0)
);

DROP TRIGGER IF EXISTS trg_mfa_credenciales_updated_at ON mfa_credenciales;
CREATE TRIGGER trg_mfa_credenciales_updated_at
BEFORE UPDATE ON mfa_credenciales
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

CREATE TABLE IF NOT EXISTS mfa_codigos_respaldo (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
    codigo_hash TEXT NOT NULL,
    usado_en TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_mfa_respaldo_usuario_vigentes
    ON mfa_codigos_respaldo (usuario_id) WHERE usado_en IS NULL;

CREATE TABLE IF NOT EXISTS mfa_pruebas_consumidas (
    jti UUID PRIMARY KEY,
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
    expira_en TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_mfa_pruebas_expira_en
    ON mfa_pruebas_consumidas (expira_en);

COMMENT ON TABLE mfa_credenciales IS
    'Secreto TOTP cifrado (AES-256-GCM, clave fuera de la BD) y estado anti-fuerza-bruta por usuario.';
COMMENT ON COLUMN mfa_credenciales.ultimo_paso_totp IS
    'Último contador TOTP aceptado; evita reutilizar un mismo código (anti-replay).';
COMMENT ON TABLE mfa_codigos_respaldo IS
    'Códigos de recuperación de un solo uso (hash bcrypt).';
COMMENT ON TABLE mfa_pruebas_consumidas IS
    'JTI de pruebas step-up ya utilizadas; garantiza uso único de cada prueba.';
