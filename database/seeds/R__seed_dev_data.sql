-- =============================================================================
-- SISTEMA INTEGRAL DE GESTIÓN BIBLIOTECARIA (BIBLIO-TK)
-- Motor: PostgreSQL 16
-- Archivo: R__seed_dev_data.sql
-- Descripción: Datos semilla repetibles e idempotentes (Flyway Repeatable Migration)
-- =============================================================================

-- 1. Categorías base mostradas en el Wireframe del Catálogo (Pág. 19)
INSERT INTO categorias (nombre, descripcion) VALUES
('Tecnología', 'Ingeniería de software, redes, algoritmos, arquitectura y sistemas'),
('Ciencias', 'Matemáticas, física, química y ciencias exactas'),
('Humanidades', 'Filosofía, historia, literatura, ética y ciencias sociales'),
('Artes', 'Diseño, arquitectura artística, música y artes visuales')
ON CONFLICT (nombre) DO NOTHING;

-- 2. Parámetros Globales del Sistema (Administrables desde el panel de Admin)
INSERT INTO configuracion_sistema (clave, valor, tipo_dato, descripcion) VALUES
('MONTO_MULTA_DIARIA', '15.00', 'NUMBER', 'Cargo en MXN generado automáticamente por cada día de retraso'),
('DIAS_PRESTAMO_DEFAULT', '14', 'NUMBER', 'Plazo estándar de préstamo en días (Acorde a credencial en Wireframe)'),
('MAX_LIBROS_DEFAULT', '3', 'NUMBER', 'Límite de ejemplares prestados simultáneamente por lector'),
('MAX_RENOVACIONES', '2', 'NUMBER', 'Cantidad máxima de veces que un alumno puede renovar un préstamo en línea')
ON CONFLICT (clave) DO NOTHING;

-- 3. Usuario Super Administrador inicial (Password de ejemplo en bcrypt: "AdminBiblio2026!")
INSERT INTO usuarios (
    matricula_o_identificador, nombre, apellidos, email, password_hash,
    carrera_o_area, rol, estado, limite_libros, dias_prestamo, fecha_aprobacion
) VALUES (
    'ADM-0001',
    'Administrador',
    'General del Sistema',
    'admin@bibliotk.utt.edu.mx',
    '$2b$10$wT8b2Z8Y9k1X5vM3nQ7pCOuR4eL6jH0gF2dS1aP9yV8cB5nM4xK2e',
    'Dirección de Tecnologías de la Información',
    'ADMIN',
    'ACTIVO',
    10,
    30,
    NOW()
)
ON CONFLICT (matricula_o_identificador) DO NOTHING;

-- 4. Registro del primer Log en el sistema (Idempotente)
INSERT INTO logs_sistema (
    usuario_id, rol_en_momento, nivel, modulo, accion, detalles_adicionales, direccion_ip
)
SELECT
    (SELECT id FROM usuarios WHERE matricula_o_identificador = 'ADM-0001'),
    'ADMIN',
    'INFO',
    'SISTEMA',
    'INICIALIZACION_BD',
    'Creación inicial del esquema de base de datos Biblio-TK y configuración por defecto.',
    '127.0.0.1'
WHERE NOT EXISTS (
    SELECT 1 FROM logs_sistema
    WHERE modulo = 'SISTEMA' AND accion = 'INICIALIZACION_BD'
);
