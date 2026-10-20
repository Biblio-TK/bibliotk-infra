-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: V1__initial_schema.sql
-- Descripción: Esquema base inicial gestionado por Flyway (Inmutable)
-- =============================================================================

-- 1. EXTENSIONES NECESARIAS
CREATE EXTENSION IF NOT EXISTS "pgcrypto"; -- Para gen_random_uuid()
CREATE EXTENSION IF NOT EXISTS "pg_trgm";  -- Para búsquedas rápidas por texto (Catálogo)

-- =============================================================================
-- 2. DEFINICIÓN DE TIPOS (ENUMS)
-- =============================================================================

-- Roles incluyendo el rol ADMIN para gestión de usuarios y logs
CREATE TYPE rol_usuario AS ENUM ('ADMIN', 'BIBLIOTECARIO', 'LECTOR');

-- Ciclo de vida de la cuenta del usuario (RF-01, RF-02 y Gestión Admin)
CREATE TYPE estado_cuenta AS ENUM ('PENDIENTE', 'ACTIVO', 'RECHAZADO', 'SUSPENDIDO', 'INACTIVO');

-- Atributos de material bibliográfico (RF-06, RF-12, Wireframes)
CREATE TYPE tipo_adquisicion AS ENUM ('COMPRA', 'DONACION', 'OTRO');
CREATE TYPE formato_material AS ENUM ('FISICO', 'DIGITAL');
CREATE TYPE estado_ejemplar AS ENUM ('DISPONIBLE', 'PRESTADO', 'SOLO_SALA', 'EN_REPARACION', 'EXTRAVIADO', 'BAJA');

-- Flujo de préstamos y sanciones (RF-08, RF-14, RF-16)
CREATE TYPE estado_prestamo AS ENUM ('ACTIVO', 'DEVUELTO', 'VENCIDO', 'PERDIDO');
CREATE TYPE motivo_multa AS ENUM ('RETRASO', 'DANO_MATERIAL', 'PERDIDA_MATERIAL');
CREATE TYPE estado_multa AS ENUM ('PENDIENTE', 'PAGADA_EFECTIVO', 'CONDONADA');

-- Niveles para el visor de Logs del Administrador (RF-17 + Sección Admin)
CREATE TYPE nivel_log AS ENUM ('INFO', 'WARNING', 'CRITICO', 'SEGURIDAD', 'SYNC_OFFLINE');

-- =============================================================================
-- 3. FUNCIÓN Y TRIGGER PARA UPDATED_AT AUTOMÁTICO
-- =============================================================================

CREATE OR REPLACE FUNCTION actualizar_timestamp_modificacion()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =============================================================================
-- 4. TABLAS: GESTIÓN DE USUARIOS, ROLES Y CREDENCIALES (RF-01, RF-02, RF-03)
-- =============================================================================

CREATE TABLE usuarios (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    matricula_o_identificador VARCHAR(50) UNIQUE NOT NULL,
    nombre VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    telefono VARCHAR(20),
    fotografia_url TEXT,
    carrera_o_area VARCHAR(120),

    rol rol_usuario NOT NULL DEFAULT 'LECTOR',
    estado estado_cuenta NOT NULL DEFAULT 'PENDIENTE',

    -- Parámetros operativos por usuario (Según Wireframe: 3 libros, 14 días)
    limite_libros INT NOT NULL DEFAULT 3 CHECK (limite_libros >= 0),
    dias_prestamo INT NOT NULL DEFAULT 14 CHECK (dias_prestamo > 0),

    -- Auditoría de aprobación/gestión de cuenta
    aprobado_por_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    fecha_aprobacion TIMESTAMPTZ,
    motivo_rechazo_o_suspension TEXT,

    ultimo_acceso TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_usuarios_updated_at
BEFORE UPDATE ON usuarios
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- Credencial Digital QR (RF-03)
CREATE TABLE credenciales_qr (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID NOT NULL UNIQUE REFERENCES usuarios(id) ON DELETE CASCADE,
    qr_token_hash TEXT UNIQUE NOT NULL,
    esta_activa BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_emision TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    fecha_expiracion TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_credenciales_qr_updated_at
BEFORE UPDATE ON credenciales_qr
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- =============================================================================
-- 5. TABLAS: CATÁLOGO Y MATERIAL BIBLIOGRÁFICO (RF-04 a RF-07, RF-11 a RF-13)
-- =============================================================================

CREATE TABLE categorias (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(80) UNIQUE NOT NULL,
    descripcion TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE autores (
    id SERIAL PRIMARY KEY,
    nombre_completo VARCHAR(150) NOT NULL,
    biografia TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Ficha bibliográfica general (ISBN / API Externa o Manual)
CREATE TABLE libros (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    isbn VARCHAR(20) UNIQUE, -- Nullable para permitir libros sin ISBN (RF-07)
    titulo VARCHAR(255) NOT NULL,
    subtitulo VARCHAR(255),
    editorial VARCHAR(120),
    anio_publicacion INT CHECK (anio_publicacion > 1000 AND anio_publicacion <= EXTRACT(YEAR FROM NOW()) + 1),
    edicion VARCHAR(50),
    idioma VARCHAR(40) DEFAULT 'Español',
    numero_paginas INT CHECK (numero_paginas > 0),
    descripcion TEXT,
    portada_url TEXT,
    formato formato_material NOT NULL DEFAULT 'FISICO',
    url_recurso_digital TEXT, -- Por si en el filtro se selecciona E-book (Wireframe Pág. 19)

    categoria_id INT REFERENCES categorias(id) ON DELETE SET NULL,
    extraido_de_api BOOLEAN NOT NULL DEFAULT FALSE,
    registrado_por_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_libros_updated_at
BEFORE UPDATE ON libros
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- Tabla pivote Muchos a Muchos: Libros <-> Autores (Para motor de recomendaciones RF-13)
CREATE TABLE libros_autores (
    libro_id UUID NOT NULL REFERENCES libros(id) ON DELETE CASCADE,
    autor_id INT NOT NULL REFERENCES autores(id) ON DELETE CASCADE,
    es_autor_principal BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (libro_id, autor_id)
);

-- Ejemplares físicos en estantería (Inventario real y ubicación topográfica RF-12)
CREATE TABLE ejemplares (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    libro_id UUID NOT NULL REFERENCES libros(id) ON DELETE CASCADE,
    codigo_inventario VARCHAR(60) UNIQUE NOT NULL, -- Código escaneable interno de la copia
    signatura_topografica VARCHAR(60) NOT NULL,    -- Ej. "QA76.73.C153 D76"

    -- Ubicación física exacta en la biblioteca (RF-12)
    pasillo VARCHAR(30) NOT NULL,
    estante VARCHAR(30) NOT NULL,
    nivel_repisa VARCHAR(30),

    -- Detalles administrativos internos (RF-06)
    adquisicion tipo_adquisicion NOT NULL DEFAULT 'COMPRA',
    fecha_adquisicion DATE NOT NULL DEFAULT CURRENT_DATE,
    costo_estimado DECIMAL(10, 2) CHECK (costo_estimado >= 0),
    donador_o_proveedor VARCHAR(150),

    estado estado_ejemplar NOT NULL DEFAULT 'DISPONIBLE',
    observaciones_condicion TEXT,

    registrado_por_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_ejemplares_updated_at
BEFORE UPDATE ON ejemplares
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- =============================================================================
-- 6. TABLAS: PRÉSTAMOS, DEVOLUCIONES, MULTAS Y OFFLINE (RF-08 a RF-10, RF-14 a RF-20)
-- =============================================================================

CREATE TABLE prestamos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE RESTRICT,
    ejemplar_id UUID NOT NULL REFERENCES ejemplares(id) ON DELETE RESTRICT,

    -- Trazabilidad del personal
    bibliotecario_salida_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    bibliotecario_recepcion_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,

    fecha_prestamo TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    fecha_limite TIMESTAMPTZ NOT NULL,
    fecha_devolucion_real TIMESTAMPTZ,

    renovaciones_usadas INT NOT NULL DEFAULT 0 CHECK (renovaciones_usadas >= 0),
    estado estado_prestamo NOT NULL DEFAULT 'ACTIVO',

    -- Revisión física obligatoria en devolución manual (RF-09)
    devuelto_con_danos BOOLEAN NOT NULL DEFAULT FALSE,
    notas_devolucion TEXT,

    -- Soporte de resiliencia Offline / PWA (RF-18, RF-19, RF-20)
    creado_offline BOOLEAN NOT NULL DEFAULT FALSE,
    id_transaccion_local UUID UNIQUE, -- Evita duplicidad al reenviar la cola de IndexedDB
    fecha_sincronizacion TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_fechas_prestamo CHECK (fecha_limite >= fecha_prestamo)
);

CREATE TRIGGER trg_prestamos_updated_at
BEFORE UPDATE ON prestamos
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- Control de Multas y Sanciones (RF-14, RF-15, RF-16, RNF-05)
CREATE TABLE multas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    prestamo_id UUID NOT NULL REFERENCES prestamos(id) ON DELETE RESTRICT,
    usuario_id UUID NOT NULL REFERENCES usuarios(id) ON DELETE RESTRICT,

    motivo motivo_multa NOT NULL DEFAULT 'RETRASO',
    dias_retraso INT NOT NULL DEFAULT 0 CHECK (dias_retraso >= 0),
    monto DECIMAL(10, 2) NOT NULL CHECK (monto >= 0),
    estado estado_multa NOT NULL DEFAULT 'PENDIENTE',

    -- Bitácora exclusiva de cobro en efectivo o condonación (RNF-05)
    gestionada_por_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    folio_recibo_efectivo VARCHAR(50),
    justificacion_condonacion TEXT,
    fecha_resolucion TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_multas_updated_at
BEFORE UPDATE ON multas
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- Bitácora de Cola de Sincronización Offline (RF-19, RF-20 y Riesgo ID 3)
CREATE TABLE cola_sincronizacion_offline (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_transaccion_local UUID UNIQUE NOT NULL,
    terminal_origen VARCHAR(100) NOT NULL,
    bibliotecario_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    tipo_operacion VARCHAR(50) NOT NULL CHECK (tipo_operacion IN ('PRESTAMO', 'DEVOLUCION')),
    payload_datos JSONB NOT NULL,
    timestamp_evento_local TIMESTAMPTZ NOT NULL, -- Prioridad por timestamp
    sincronizado_exitosamente BOOLEAN NOT NULL DEFAULT TRUE,
    mensaje_error_conflicto TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =============================================================================
-- 7. TABLAS: MÓDULO DE ADMINISTRADOR (AUDITORÍA, LOGS DEL SISTEMA Y CONFIGURACIÓN)
-- =============================================================================

CREATE TABLE logs_sistema (
    id BIGSERIAL PRIMARY KEY,
    usuario_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    rol_en_momento rol_usuario,

    nivel nivel_log NOT NULL DEFAULT 'INFO',
    modulo VARCHAR(50) NOT NULL, -- Ej: 'AUTH', 'USUARIOS', 'INVENTARIO', 'PRESTAMOS', 'MULTAS', 'SYNC'
    accion VARCHAR(100) NOT NULL, -- Ej: 'CREAR_BIBLIOTECARIO', 'CAMBIAR_ROL', 'CONDONAR_MULTA', 'BAJA_LIBRO'

    entidad_afectada VARCHAR(50), -- Nombre de la tabla (ej. 'usuarios', 'multas')
    entidad_id UUID,              -- UUID del registro afectado

    -- Snapshots JSONB para que el Administrador audite cambios exactos
    datos_anteriores JSONB,
    datos_nuevos JSONB,
    detalles_adicionales TEXT,

    direccion_ip VARCHAR(45),
    user_agent TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE configuracion_sistema (
    clave VARCHAR(60) PRIMARY KEY,
    valor VARCHAR(255) NOT NULL,
    tipo_dato VARCHAR(20) NOT NULL DEFAULT 'NUMBER' CHECK (tipo_dato IN ('STRING', 'NUMBER', 'BOOLEAN', 'JSON')),
    descripcion TEXT NOT NULL,
    actualizado_por_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_configuracion_updated_at
BEFORE UPDATE ON configuracion_sistema
FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_modificacion();

-- =============================================================================
-- 8. ÍNDICES DE RENDIMIENTO Y REGLAS DE INTEGRIDAD
-- =============================================================================

-- Regla crítica: Un mismo ejemplar físico NO puede tener dos préstamos ACTIVOS o VENCIDOS al mismo tiempo
CREATE UNIQUE INDEX idx_unico_ejemplar_prestado
ON prestamos (ejemplar_id)
WHERE estado IN ('ACTIVO', 'VENCIDO');

-- Índices para búsquedas en el Catálogo Público (RF-11, RF-12)
CREATE INDEX idx_libros_isbn ON libros(isbn);
CREATE INDEX idx_libros_categoria ON libros(categoria_id);
CREATE INDEX idx_libros_titulo_trgm ON libros USING gin (titulo gin_trgm_ops);
CREATE INDEX idx_autores_nombre_trgm ON autores USING gin (nombre_completo gin_trgm_ops);
CREATE INDEX idx_ejemplares_libro_estado ON ejemplares(libro_id, estado);

-- Índices para operación diaria (Préstamos y Multas)
CREATE INDEX idx_prestamos_usuario_estado ON prestamos(usuario_id, estado);
CREATE INDEX idx_prestamos_fecha_limite ON prestamos(fecha_limite) WHERE estado = 'ACTIVO';
CREATE INDEX idx_multas_usuario_estado ON multas(usuario_id, estado);

-- Índices para el Panel de Administrador (Gestión de Usuarios y Visor de Logs)
CREATE INDEX idx_usuarios_rol_estado ON usuarios(rol, estado);
CREATE INDEX idx_logs_fecha_desc ON logs_sistema(created_at DESC);
CREATE INDEX idx_logs_usuario ON logs_sistema(usuario_id);
CREATE INDEX idx_logs_modulo_nivel ON logs_sistema(modulo, nivel);
