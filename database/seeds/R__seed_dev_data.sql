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

-- 3. Usuarios iniciales de prueba por rol:
--    - ADMIN:         ADM-0001 / admin@bibliotk.utt.edu.mx         / AdminBiblio2026!
--    - BIBLIOTECARIO: BIB-0001 / bibliotecario@bibliotk.utt.edu.mx / BiblioStaff2026!
--    - LECTOR:        20260001 / lector@bibliotk.utt.edu.mx        / LectorBiblio2026!
INSERT INTO usuarios (
    matricula_o_identificador, nombre, apellidos, email, password_hash,
    telefono, carrera_o_area, rol, estado, limite_libros, dias_prestamo, fecha_aprobacion,
    acepto_terminos, fecha_consentimiento_datos
) VALUES
(
    'ADM-0001',
    'Administrador',
    'General del Sistema',
    'admin@bibliotk.utt.edu.mx',
    '$2b$10$OhcqiO7AN4VfkOWvhlNuU.ZOrN6el6bOF6H11GrDARdHygSMjRiBu',
    '8711000001',
    'Dirección de Tecnologías de la Información',
    'ADMIN',
    'ACTIVO',
    10,
    30,
    NOW(),
    TRUE,
    NOW()
),
(
    'BIB-0001',
    'Laura Elena',
    'Mendoza Garza',
    'bibliotecario@bibliotk.utt.edu.mx',
    '$2b$10$VpQB8GEIPmGmSHxq1kVKxOsEtXYWeMH1oC7OrG.ndtLwfFdOwejKu',
    '8711000002',
    'Coordinación de Servicios Bibliotecarios',
    'BIBLIOTECARIO',
    'ACTIVO',
    5,
    14,
    NOW(),
    TRUE,
    NOW()
),
(
    '20260001',
    'Carlos Eduardo',
    'Ramírez Treviño',
    'lector@bibliotk.utt.edu.mx',
    '$2b$10$0gyC2EIQ09ei12ckBMKLau1n1Pc4GKUNK4T0/rQRpFERfqrZJnE6C',
    '8711000003',
    'Ingeniería en Desarrollo y Gestión de Software',
    'LECTOR',
    'ACTIVO',
    3,
    14,
    NOW(),
    TRUE,
    NOW()
)
ON CONFLICT (matricula_o_identificador) DO UPDATE SET
    password_hash = EXCLUDED.password_hash,
    email = EXCLUDED.email,
    rol = EXCLUDED.rol,
    estado = EXCLUDED.estado,
    acepto_terminos = TRUE,
    fecha_consentimiento_datos = COALESCE(usuarios.fecha_consentimiento_datos, EXCLUDED.fecha_consentimiento_datos);

-- 4. Credenciales digitales QR para los usuarios iniciales activos
INSERT INTO credenciales_qr (usuario_id, qr_token_hash, esta_activa, fecha_emision)
SELECT id, 'QR-BIBLIOTK-' || matricula_o_identificador, TRUE, NOW()
FROM usuarios
WHERE matricula_o_identificador IN ('ADM-0001', 'BIB-0001', '20260001')
ON CONFLICT (usuario_id) DO NOTHING;

-- 5. Registro del primer Log en el sistema (Idempotente)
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
