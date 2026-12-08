-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V11__preguntas_seguridad.sql
-- Descripción: Pregunta de seguridad por usuario como segundo método de
--              recuperación de contraseña (además del token por correo de V9).
--              La respuesta se normaliza (minúsculas, sin acentos ni espacios
--              extremos) y se guarda solo como hash bcrypt. Incluye control
--              anti-fuerza-bruta por intentos fallidos y bloqueo temporal.
-- =============================================================================

CREATE TABLE IF NOT EXISTS preguntas_seguridad_usuario (
    usuario_id UUID PRIMARY KEY REFERENCES usuarios(id) ON DELETE CASCADE,
    pregunta VARCHAR(200) NOT NULL,
    respuesta_hash TEXT NOT NULL,
    intentos_fallidos INTEGER NOT NULL DEFAULT 0,
    bloqueada_hasta TIMESTAMPTZ NULL,
    actualizada_en TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_preguntas_seguridad_pregunta_no_vacia CHECK (char_length(btrim(pregunta)) > 0),
    CONSTRAINT chk_preguntas_seguridad_intentos_fallidos CHECK (intentos_fallidos >= 0),
    -- Garantiza en la propia BD que nunca se guarde la respuesta en claro.
    CONSTRAINT chk_preguntas_seguridad_respuesta_bcrypt
        CHECK (respuesta_hash ~ '^\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$')
);

CREATE OR REPLACE FUNCTION actualizar_preguntas_seguridad_actualizada_en()
RETURNS TRIGGER AS $$
BEGIN
    NEW.actualizada_en = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_preguntas_seguridad_actualizada_en ON preguntas_seguridad_usuario;
CREATE TRIGGER trg_preguntas_seguridad_actualizada_en
BEFORE UPDATE ON preguntas_seguridad_usuario
FOR EACH ROW EXECUTE FUNCTION actualizar_preguntas_seguridad_actualizada_en();

COMMENT ON TABLE preguntas_seguridad_usuario IS
    'Pregunta secreta por usuario para recuperar la contraseña sin correo. Nunca almacena la respuesta en claro.';
COMMENT ON COLUMN preguntas_seguridad_usuario.pregunta IS
    'Texto de la pregunta mostrado al usuario durante la recuperación.';
COMMENT ON COLUMN preguntas_seguridad_usuario.respuesta_hash IS
    'Hash bcrypt de la respuesta normalizada (minúsculas, sin acentos ni espacios extremos).';
COMMENT ON COLUMN preguntas_seguridad_usuario.intentos_fallidos IS
    'Respuestas incorrectas consecutivas; se reinicia al acertar.';
COMMENT ON COLUMN preguntas_seguridad_usuario.bloqueada_hasta IS
    'Hasta cuándo se rechazan intentos tras superar el límite de fallos; NULL si no está bloqueada.';
