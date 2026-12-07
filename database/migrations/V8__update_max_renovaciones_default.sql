-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V8__update_max_renovaciones_default.sql
-- Descripción: Ajusta de forma controlada el límite por defecto de
--              MAX_RENOVACIONES de '2' a '1' cuando el administrador no lo haya
--              personalizado manualmente (actualizado_por_id IS NULL).
-- =============================================================================

UPDATE configuracion_sistema
SET valor = '1',
    descripcion = 'Cantidad máxima de veces que un alumno puede renovar un préstamo en línea (1 por préstamo dentro de la ventana previa al vencimiento)',
    updated_at = NOW()
WHERE clave = 'MAX_RENOVACIONES'
  AND valor = '2'
  AND actualizado_por_id IS NULL;
