# Diagrama Entidad-Relación (ER) - Biblio-TK

Este documento contiene la representación viva y exacta del esquema de base de datos PostgreSQL definido en [`V1__initial_schema.sql`](../migrations/V1__initial_schema.sql).

> **Regla de Gobernanza:** Cualquier migración incremental (`V2__...`, `V3__...`) requiere actualizar obligatoriamente este diagrama en el mismo Pull Request.

## Diagrama Mermaid (`erDiagram`)

```mermaid
erDiagram
    usuarios ||--o| credenciales_qr : "posee (usuario_id)"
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

    usuarios {
        UUID id PK
        VARCHAR matricula_o_identificador UK
        VARCHAR nombre
        VARCHAR apellidos
        VARCHAR email UK
        TEXT password_hash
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
