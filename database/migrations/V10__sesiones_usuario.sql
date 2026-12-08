-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V10__sesiones_usuario.sql
-- Descripción: Registro de sesiones por dispositivo para el manejo de
--              multisesiones: listado de sesiones activas y cierre remoto de
--              una sesión concreta. Cada JWT emitido lleva el `jti` de su fila;
--              una sesión con `revocada_en` no nulo o `expira_en` vencido deja
--              de ser válida. Migración aditiva: no modifica tablas existentes.
-- =============================================================================

CREATE TABLE IF NOT EXISTS sesiones_usuario (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
    jti UUID NOT NULL UNIQUE,
    user_agent VARCHAR(512) NULL,
    ip INET NULL,
    dispositivo VARCHAR(120) NULL,
    creada_en TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ultima_actividad_en TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expira_en TIMESTAMPTZ NOT NULL,
    revocada_en TIMESTAMPTZ NULL,
    revocada_por UUID NULL REFERENCES usuarios(id) ON DELETE SET NULL,
    CONSTRAINT chk_sesiones_usuario_expira_despues_de_creada CHECK (expira_en > creada_en),
    CONSTRAINT chk_sesiones_usuario_revocada_por_requiere_revocada_en
        CHECK (revocada_por IS NULL OR revocada_en IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_sesiones_usuario_activas
    ON sesiones_usuario (usuario_id) WHERE revocada_en IS NULL;

CREATE INDEX IF NOT EXISTS idx_sesiones_usuario_expira_en
    ON sesiones_usuario (expira_en);

COMMENT ON TABLE sesiones_usuario IS
    'Sesiones autenticadas por dispositivo; permite listar sesiones activas y cerrarlas de forma remota.';
COMMENT ON COLUMN sesiones_usuario.jti IS
    'Identificador único (claim jti) del JWT emitido para esta sesión.';
COMMENT ON COLUMN sesiones_usuario.user_agent IS
    'Cabecera User-Agent original del cliente, truncada a 512 caracteres.';
COMMENT ON COLUMN sesiones_usuario.dispositivo IS
    'Navegador y sistema operativo en forma legible (p. ej. "Chrome en Windows").';
COMMENT ON COLUMN sesiones_usuario.ultima_actividad_en IS
    'Último instante en que la sesión realizó una petición autenticada.';
COMMENT ON COLUMN sesiones_usuario.revocada_en IS
    'Instante del cierre de sesión (propio, remoto o por cambio de contraseña); NULL mientras siga activa.';
COMMENT ON COLUMN sesiones_usuario.revocada_por IS
    'Usuario que cerró la sesión; NULL si la cerró el sistema o si sigue activa.';
