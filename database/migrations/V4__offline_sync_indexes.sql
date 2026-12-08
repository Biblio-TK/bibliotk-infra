-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V4__offline_sync_indexes.sql
-- Descripción: Agrega índices de rendimiento en cola_sincronizacion_offline
--              para consultas de estado/timestamp y operador (RF-19, RF-20)
-- =============================================================================

CREATE INDEX IF NOT EXISTS idx_cola_sync_estado_timestamp
    ON cola_sincronizacion_offline (sincronizado_exitosamente, timestamp_evento_local DESC);

CREATE INDEX IF NOT EXISTS idx_cola_sync_bibliotecario_id
    ON cola_sincronizacion_offline (bibliotecario_id);
