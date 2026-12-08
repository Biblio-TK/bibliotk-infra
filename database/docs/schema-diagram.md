# Diagrama Entidad-Relación (ER) - Biblio-TK

Este documento contiene la representación viva y exacta del esquema de base de datos PostgreSQL definido en [`V1__initial_schema.sql`](../migrations/V1__initial_schema.sql), extendido en [`V2__optimize_catalog_indexes.sql`](../migrations/V2__optimize_catalog_indexes.sql), [`V3__add_usuarios_consentimiento_datos.sql`](../migrations/V3__add_usuarios_consentimiento_datos.sql), [`V4__offline_sync_indexes.sql`](../migrations/V4__offline_sync_indexes.sql), [`V5__add_mfa.sql`](../migrations/V5__add_mfa.sql), [`V6__libros_costo_estimado.sql`](../migrations/V6__libros_costo_estimado.sql), [`V7__solicitudes_autoprestamo.sql`](../migrations/V7__solicitudes_autoprestamo.sql), [`V8__update_max_renovaciones_default.sql`](../migrations/V8__update_max_renovaciones_default.sql), [`V9__password_reset.sql`](../migrations/V9__password_reset.sql), [`V10__sesiones_usuario.sql`](../migrations/V10__sesiones_usuario.sql) y [`V11__preguntas_seguridad.sql`](../migrations/V11__preguntas_seguridad.sql).

> **Regla de Gobernanza:** Cualquier migración incremental (`V2__...`, `V3__...`) requiere actualizar obligatoriamente este diagrama en el mismo Pull Request.

## Diagrama Mermaid (`erDiagram`)

```mermaid
erDiagram
    usuarios ||--o| credenciales_qr : "posee (usuario_id)"
    usuarios ||--o| mfa_credenciales : "configura MFA (usuario_id)"
    usuarios ||--o{ mfa_codigos_respaldo : "respaldo MFA (usuario_id)"
    usuarios ||--o{ mfa_pruebas_consumidas : "consume pruebas step-up (usuario_id)"
    usuarios ||--o{ tokens_recuperacion_password : "genera (usuario_id)"
    usuarios ||--o{ sesiones_usuario : "inicia (usuario_id)"
    usuarios ||--o{ sesiones_usuario : "revoca (revocada_por)"
    usuarios ||--o| preguntas_seguridad_usuario : "configura (usuario_id)"
    usuarios ||--o{ usuarios : "aprueba (aprobado_por_id)"
    usuarios ||--o{ libros : "registra (registrado_por_id)"
    usuarios ||--o{ ejemplares : "registra (registrado_por_id)"
    usuarios ||--o{ prestamos : "solicita (usuario_id)"
    usuarios ||--o{ prestamos : "entrega (bibliotecario_salida_id)"
    usuarios ||--o{ prestamos : "recibe (bibliotecario_recepcion_id)"
    usuarios ||--o{ multas : "adeuda (usuario_id)"
    usuarios ||--o{ multas : "gestiona (gestionada_por_id)"
    usuarios ||--o{ cola_sincronizacion_offline : "opera (bibliotecario_id)"
    usuarios ||--o{ logs_sistema : "genera (usuario_id)"
    usuarios ||--o{ configuracion_sistema : "actualiza (actualizado_por_id)"

    categorias ||--o{ libros : "clasifica (categoria_id)"
    libros ||--o{ libros_autores : "tiene (libro_id)"
    autores ||--o{ libros_autores : "escribe (autor_id)"
    libros ||--o{ ejemplares : "dispone_de (libro_id)"
    ejemplares ||--o{ prestamos : "se_presta_en (ejemplar_id)"
    prestamos ||--o{ multas : "origina (prestamo_id)"
    usuarios ||--o{ solicitudes_autoprestamo : "crea (usuario_id)"
    usuarios ||--o{ solicitudes_autoprestamo : "autoriza (bibliotecario_autorizador_id)"
    solicitudes_autoprestamo ||--o{ solicitudes_autoprestamo_ejemplares : "contiene (solicitud_id)"
    ejemplares ||--o{ solicitudes_autoprestamo_ejemplares : "referencia (ejemplar_id)"
    prestamos ||--o| solicitudes_autoprestamo_ejemplares : "materializa (prestamo_id)"

    usuarios {
        UUID id PK
        VARCHAR matricula_o_identificador UK
        VARCHAR nombre
        VARCHAR apellidos
        VARCHAR email UK
        TEXT password_hash
        TIMESTAMPTZ password_actualizado_en
        VARCHAR telefono
        TEXT fotografia_url
        VARCHAR carrera_o_area
        rol_usuario rol
        estado_cuenta estado
        INT limite_libros
        INT dias_prestamo
        UUID aprobado_por_id FK
        TIMESTAMPTZ fecha_aprobacion
        TEXT motivo_rechazo_o_suspension
        BOOLEAN acepto_terminos
        TIMESTAMPTZ fecha_consentimiento_datos
        TIMESTAMPTZ ultimo_acceso
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    credenciales_qr {
        UUID id PK
        UUID usuario_id FK,UK
        TEXT qr_token_hash UK
        BOOLEAN esta_activa
        TIMESTAMPTZ fecha_emision
        TIMESTAMPTZ fecha_expiracion
        TIMESTAMPTZ updated_at
    }

    mfa_credenciales {
        UUID id PK
        UUID usuario_id FK,UK
        TEXT secreto_cifrado
        BOOLEAN habilitado
        BIGINT ultimo_paso_totp
        INTEGER intentos_fallidos
        TIMESTAMPTZ bloqueado_hasta
        TIMESTAMPTZ fecha_activacion
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    mfa_codigos_respaldo {
        UUID id PK
        UUID usuario_id FK
        TEXT codigo_hash
        TIMESTAMPTZ usado_en
        TIMESTAMPTZ created_at
    }

    mfa_pruebas_consumidas {
        UUID jti PK
        UUID usuario_id FK
        TIMESTAMPTZ expira_en
    }

    tokens_recuperacion_password {
        UUID id PK
        UUID usuario_id FK
        TEXT token_hash UK
        TIMESTAMPTZ expira_en
        TIMESTAMPTZ usado_en
        VARCHAR ip_solicitud
        TIMESTAMPTZ created_at
    }

    sesiones_usuario {
        UUID id PK
        UUID usuario_id FK
        UUID jti UK
        VARCHAR user_agent
        INET ip
        VARCHAR dispositivo
        TIMESTAMPTZ creada_en
        TIMESTAMPTZ ultima_actividad_en
        TIMESTAMPTZ expira_en
        TIMESTAMPTZ revocada_en
        UUID revocada_por FK
    }

    preguntas_seguridad_usuario {
        UUID usuario_id PK,FK
        VARCHAR pregunta
        TEXT respuesta_hash
        INT intentos_fallidos
        TIMESTAMPTZ bloqueada_hasta
        TIMESTAMPTZ actualizada_en
    }

    categorias {
        SERIAL id PK
        VARCHAR nombre UK
        TEXT descripcion
        TIMESTAMPTZ created_at
    }

    autores {
        SERIAL id PK
        VARCHAR nombre_completo
        TEXT biografia
        TIMESTAMPTZ created_at
    }

    libros {
        UUID id PK
        VARCHAR isbn UK
        VARCHAR titulo
        VARCHAR subtitulo
        VARCHAR editorial
        INT anio_publicacion
        VARCHAR edicion
        VARCHAR idioma
        INT numero_paginas
        TEXT descripcion
        TEXT portada_url
        formato_material formato
        TEXT url_recurso_digital
        INT categoria_id FK
        DECIMAL costo_estimado
        BOOLEAN extraido_de_api
        UUID registrado_por_id FK
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    libros_autores {
        UUID libro_id PK,FK
        INT autor_id PK,FK
        BOOLEAN es_autor_principal
    }

    ejemplares {
        UUID id PK
        UUID libro_id FK
        VARCHAR codigo_inventario UK
        VARCHAR signatura_topografica
        VARCHAR pasillo
        VARCHAR estante
        VARCHAR nivel_repisa
        tipo_adquisicion adquisicion
        DATE fecha_adquisicion
        DECIMAL costo_estimado
        VARCHAR donador_o_proveedor
        estado_ejemplar estado
        TEXT observaciones_condicion
        UUID registrado_por_id FK
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    prestamos {
        UUID id PK
        UUID usuario_id FK
        UUID ejemplar_id FK
        UUID bibliotecario_salida_id FK
        UUID bibliotecario_recepcion_id FK
        TIMESTAMPTZ fecha_prestamo
        TIMESTAMPTZ fecha_limite
        TIMESTAMPTZ fecha_devolucion_real
        INT renovaciones_usadas
        estado_prestamo estado
        BOOLEAN devuelto_con_danos
        TEXT notas_devolucion
        BOOLEAN creado_offline
        UUID id_transaccion_local UK
        TIMESTAMPTZ fecha_sincronizacion
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    multas {
        UUID id PK
        UUID prestamo_id FK
        UUID usuario_id FK
        motivo_multa motivo
        INT dias_retraso
        DECIMAL monto
        estado_multa estado
        UUID gestionada_por_id FK
        VARCHAR folio_recibo_efectivo
        TEXT justificacion_condonacion
        TIMESTAMPTZ fecha_resolucion
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    cola_sincronizacion_offline {
        UUID id PK
        UUID id_transaccion_local UK
        VARCHAR terminal_origen
        UUID bibliotecario_id FK
        VARCHAR tipo_operacion
        JSONB payload_datos
        TIMESTAMPTZ timestamp_evento_local
        BOOLEAN sincronizado_exitosamente
        TEXT mensaje_error_conflicto
        TIMESTAMPTZ created_at
    }

    logs_sistema {
        BIGSERIAL id PK
        UUID usuario_id FK
        rol_usuario rol_en_momento
        nivel_log nivel
        VARCHAR modulo
        VARCHAR accion
        VARCHAR entidad_afectada
        UUID entidad_id
        JSONB datos_anteriores
        JSONB datos_nuevos
        TEXT detalles_adicionales
        VARCHAR direccion_ip
        TEXT user_agent
        TIMESTAMPTZ created_at
    }

    configuracion_sistema {
        VARCHAR clave PK
        VARCHAR valor
        VARCHAR tipo_dato
        TEXT descripcion
        UUID actualizado_por_id FK
        TIMESTAMPTZ updated_at
    }

    solicitudes_autoprestamo {
        UUID id PK
        VARCHAR folio UK
        UUID usuario_id FK
        UUID bibliotecario_autorizador_id FK
        estado_solicitud_autoprestamo estado
        TIMESTAMPTZ expira_en
        TIMESTAMPTZ autorizada_en
        TIMESTAMPTZ cancelada_en
        TEXT motivo_cancelacion
        TIMESTAMPTZ created_at
        TIMESTAMPTZ updated_at
    }

    solicitudes_autoprestamo_ejemplares {
        UUID id PK
        UUID solicitud_id FK
        UUID ejemplar_id FK
        BOOLEAN autorizado
        UUID prestamo_id FK
        TIMESTAMPTZ created_at
    }
```

## Tipos Enumerados (`ENUM`)

| Tipo | Valores Permitidos |
| :--- | :--- |
| `rol_usuario` | `ADMIN`, `BIBLIOTECARIO`, `LECTOR` |
| `estado_cuenta` | `PENDIENTE`, `ACTIVO`, `RECHAZADO`, `SUSPENDIDO`, `INACTIVO` |
| `tipo_adquisicion` | `COMPRA`, `DONACION`, `OTRO` |
| `formato_material` | `FISICO`, `DIGITAL` |
| `estado_ejemplar` | `DISPONIBLE`, `PRESTADO`, `SOLO_SALA`, `EN_REPARACION`, `EXTRAVIADO`, `BAJA` |
| `estado_prestamo` | `ACTIVO`, `DEVUELTO`, `VENCIDO`, `PERDIDO` |
| `motivo_multa` | `RETRASO`, `DANO_MATERIAL`, `PERDIDA_MATERIAL` |
| `estado_multa` | `PENDIENTE`, `PAGADA_EFECTIVO`, `CONDONADA` |
| `nivel_log` | `INFO`, `WARNING`, `CRITICO`, `SEGURIDAD`, `SYNC_OFFLINE` |
| `estado_solicitud_autoprestamo` | `PENDIENTE`, `AUTORIZADA`, `CANCELADA`, `EXPIRADA` |

## Índices de Rendimiento (V1 + V2 + V4 + V6 + V7 + V9 + V10)

| Índice | Tabla | Columnas / Expresión | Tipo | Migración | Propósito |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `idx_libros_titulo_trgm` | `libros` | `titulo` (`gin_trgm_ops`) | GIN (`pg_trgm`) | `V1` | Búsqueda parcial `ILIKE` por título (RF-11) |
| `idx_libros_subtitulo_trgm` | `libros` | `subtitulo` (`gin_trgm_ops`) | GIN (`pg_trgm`) | `V2` | Búsqueda parcial `ILIKE` por subtítulo sin degradar a Seq Scan |
| `idx_libros_isbn_trgm` | `libros` | `isbn` (`gin_trgm_ops`) | GIN (`pg_trgm`) | `V2` | Búsqueda parcial `ILIKE` por ISBN en catálogo |
| `idx_libros_editorial_trgm` | `libros` | `editorial` (`gin_trgm_ops`) | GIN (`pg_trgm`) | `V2` | Búsqueda parcial `ILIKE` por editorial en inventario |
| `idx_autores_nombre_trgm` | `autores` | `nombre_completo` (`gin_trgm_ops`) | GIN (`pg_trgm`) | `V1` | Búsqueda parcial `ILIKE` por autor (RF-11) |
| `idx_categorias_nombre_trgm` | `categorias` | `nombre` (`gin_trgm_ops`) | GIN (`pg_trgm`) | `V2` | Búsqueda parcial `ILIKE` por nombre de categoría |
| `idx_libros_isbn` | `libros` | `isbn` | B-Tree | `V1` | Búsqueda exacta por ISBN |
| `idx_libros_categoria` | `libros` | `categoria_id` | B-Tree | `V1` | Filtrado por categoría y conteo de catálogo |
| `idx_libros_categoria_formato` | `libros` | `categoria_id, formato` | B-Tree | `V2` | Filtrado combinado por facetas (categoría + formato) |
| `idx_libros_autores_autor_id` | `libros_autores` | `autor_id, libro_id` | B-Tree | `V2` | Cruce inverso autor → libros y recomendaciones |
| `idx_ejemplares_libro_estado` | `ejemplares` | `libro_id, estado` | B-Tree | `V1` | Cálculo de disponibilidad por libro (RF-12) |
| `idx_ejemplares_ubicacion` | `ejemplares` | `pasillo, estante` | B-Tree | `V2` | Consultas de ubicación topográfica exacta (RF-12) |
| `idx_ejemplares_disponibles_libro` | `ejemplares` | `libro_id` (`WHERE estado = 'DISPONIBLE'`) | B-Tree parcial | `V2` | Verificación rápida de disponibilidad inmediata |
| `idx_cola_sync_estado_timestamp` | `cola_sincronizacion_offline` | `sincronizado_exitosamente, timestamp_evento_local DESC` | B-Tree | `V4` | Filtrado de sincronizaciones pendientes/exitosas por orden cronológico (RF-19, RF-20) |
| `idx_ejemplares_ubicacion_completa` | `ejemplares` | `pasillo, estante, nivel_repisa` | B-Tree | `V6` | Catálogo deduplicado de ubicaciones físicas (`GET /libros/ubicaciones`) |
| `idx_solicitudes_autoprestamo_estado_expira` | `solicitudes_autoprestamo` | `estado, expira_en` | B-Tree | `V7` | Listado y expiración de solicitudes pendientes de autopréstamo |
| `idx_solicitudes_autoprestamo_usuario_estado` | `solicitudes_autoprestamo` | `usuario_id, estado` | B-Tree | `V7` | Consulta de solicitudes por lector |
| `idx_solicitudes_autoprestamo_created_at` | `solicitudes_autoprestamo` | `created_at DESC` | B-Tree | `V7` | Ordenamiento cronológico descendente de solicitudes |
| `idx_solicitudes_autoprestamo_ejemplares_solicitud` | `solicitudes_autoprestamo_ejemplares` | `solicitud_id` | B-Tree | `V7` | Hidratación en lote de ejemplares por solicitud |
| `idx_solicitudes_autoprestamo_ejemplares_ejemplar` | `solicitudes_autoprestamo_ejemplares` | `ejemplar_id` | B-Tree | `V7` | Auditoría y trazabilidad por ejemplar solicitado |
| `idx_cola_sync_bibliotecario_id` | `cola_sincronizacion_offline` | `bibliotecario_id` | B-Tree | `V4` | Consulta de historial y bitácora offline por operador |
| `idx_tokens_recuperacion_password_usuario_id` | `tokens_recuperacion_password` | `usuario_id` | B-Tree | `V9` | Búsqueda e invalidación de tokens vigentes por usuario |
| `idx_tokens_recuperacion_password_expira_en` | `tokens_recuperacion_password` | `expira_en` | B-Tree | `V9` | Consulta y limpieza de tokens expirados |
| `idx_sesiones_usuario_activas` | `sesiones_usuario` | `usuario_id` (`WHERE revocada_en IS NULL`) | B-Tree parcial | `V10` | Listado de sesiones activas por usuario y cierre remoto |
| `idx_sesiones_usuario_expira_en` | `sesiones_usuario` | `expira_en` | B-Tree | `V10` | Consulta y limpieza de sesiones expiradas |
