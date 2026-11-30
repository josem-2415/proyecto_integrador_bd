-- =====================================================================
-- datos-prueba.sql  ·  Datos de prueba normalizados (Hito 3 / Hito 4)
--
-- Requisitos: esquema biblioteca (postgres/init/01_esquema.sql) con los
-- libros y lectores semilla ya cargados (S14-carga-libros.sql y
-- S14-carga-lectores.sql con libros_semilla.csv y lectores_semilla.csv).
--
-- Uso (desde la raíz del repo):
--   docker compose exec postgres psql -U curso -d curso -f /scripts/Proyecto/datos-prueba.sql
--   docker compose exec postgres psql -U curso -d curso -f /scripts/Proyecto/reportes.sql
-- =====================================================================
\set ON_ERROR_STOP on
SET search_path TO biblioteca, public;

BEGIN;

-- Si el trigger validar_prestamo ya existe (Hito 4), se desactiva solo durante
-- la carga de casos históricos de prueba (incluye lectores con mora y >3 libros).
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'validar_prestamo') THEN
        ALTER TABLE prestamo DISABLE TRIGGER validar_prestamo;
    END IF;
END $$;

-- 1. Bibliotecario que registra los préstamos y devoluciones.
INSERT INTO usuario (documento, nombres, apellidos, correo, telefono, password_hash, id_rol)
VALUES ('9000000001', 'Bibliotecario', 'De Prueba', 'bibliotecario.prueba@correo-ejemplo.edu.co',
        '3009000001', crypt('9000000001', gen_salt('bf')),
        (SELECT id FROM rol WHERE nombre = 'bibliotecario'))
ON CONFLICT (documento) DO NOTHING;

-- 2. Empezar de cero: reinicia los id de prestamo de 1 a 100.
TRUNCATE devolucion, prestamo RESTART IDENTITY;

-- 3. Los 100 préstamos (d = CURRENT_DATE), sin columna estado (se calcula en prestamo_estado).
INSERT INTO prestamo (id_lector, isbn, numero_ejemplar, id_bibliotecario,
                      fecha_prestamo, fecha_esperada_devolucion)
SELECT u.id, v.isbn, v.ejemplar,
       (SELECT id FROM usuario WHERE documento = '9000000001'),
       CURRENT_DATE + v.dias_prestamo,
       CURRENT_DATE + v.dias_esperada
FROM (VALUES
  --  n  lector        libro            ej  prestado esperada
  ( 1, '1000000001', '9780000000001', 1, -60, -46),  -- Mariana / Cien años (devuelto)
  ( 2, '1000000001', '9780000000004', 1, -45, -31),  -- Mariana / Rayuela (devuelto)
  ( 3, '1000000001', '9780000000007', 1, -30, -16),  -- Mariana / Ficciones (devuelto)
  ( 4, '1000000002', '9780000000001', 2, -55, -41),  -- Santiago / Cien años (devuelto)
  ( 5, '1000000002', '9780000000004', 2, -40, -26),  -- Santiago / Rayuela (devuelto)
  ( 6, '1000000002', '9780000000009', 1, -35, -21),  -- Santiago / Quijote (devuelto tarde)
  ( 7, '1000000004', '9780000000007', 2, -40, -26),  -- Juan David / Ficciones (en_mora 26 días)
  ( 8, '1000000004', '9780000000001', 3, -20,  -6),  -- Juan David / Cien años (en_mora 6 días)
  ( 9, '1000000004', '9780000000004', 3, -14,   0),  -- Juan David / Rayuela (vence hoy -> activo)
  (10, '1000000003', '9780000000010', 1, -30, -16),  -- Valentina / La sombra del viento (en_mora 16 días)
  (11, '1000000003', '9780000000001', 4,  -9,   5),  -- Valentina / Cien años (activo)
  (12, '1000000005', '9780000000005', 1, -16,  -2),  -- Camila / Pedro Páramo (en_mora 2 días)
  (13, '1000000005', '9780000000005', 2, -70, -56),  -- Camila / Pedro Páramo (devuelto)
  -- Juan David (caso 4): 6 préstamos más, abiertos y a tiempo (vencen en d+9).
  ( 14, '1000000004', '9780000000032', 2,   -5,    9),
  ( 15, '1000000004', '9780000000017', 2,   -5,    9),
  ( 16, '1000000004', '9780000000014', 2,   -5,    9),
  ( 17, '1000000004', '9780000000022', 2,   -5,    9),
  ( 18, '1000000004', '9780000000031', 2,   -5,    9),
  ( 19, '1000000004', '9780000000028', 2,   -5,    9),
  -- Relleno (20-100): 81 préstamos devueltos a tiempo.
  ( 20, '1000000001', '9780000000009', 1,  -30,  -16),
  ( 21, '1000000001', '9780000000032', 1,  -37,  -23),
  ( 22, '1000000001', '9780000000023', 1,  -44,  -30),
  ( 23, '1000000001', '9780000000031', 1,  -51,  -37),
  ( 24, '1000000001', '9780000000030', 1,  -58,  -44),
  ( 25, '1000000002', '9780000000029', 1,  -65,  -51),
  ( 26, '1000000002', '9780000000010', 1,  -72,  -58),
  ( 27, '1000000002', '9780000000022', 1,  -79,  -65),
  ( 28, '1000000002', '9780000000017', 1,  -86,  -72),
  ( 29, '1000000002', '9780000000016', 1,  -93,  -79),
  ( 30, '1000000006', '9780000000010', 2, -100,  -86),
  ( 31, '1000000006', '9780000000018', 1, -107,  -93),
  ( 32, '1000000006', '9780000000002', 1, -114, -100),
  ( 33, '1000000006', '9780000000014', 1, -121, -107),
  ( 34, '1000000006', '9780000000017', 2, -128, -114),
  ( 35, '1000000007', '9780000000027', 1, -135, -121),
  ( 36, '1000000007', '9780000000026', 1, -142, -128),
  ( 37, '1000000007', '9780000000017', 3, -149, -135),
  ( 38, '1000000007', '9780000000011', 1, -156, -142),
  ( 39, '1000000007', '9780000000006', 1, -163, -149),
  ( 40, '1000000008', '9780000000024', 1, -170, -156),
  ( 41, '1000000008', '9780000000028', 1, -177, -163),
  ( 42, '1000000008', '9780000000004', 1, -184, -170),
  ( 43, '1000000008', '9780000000007', 1, -191, -177),
  ( 44, '1000000008', '9780000000032', 2, -198, -184),
  ( 45, '1000000009', '9780000000014', 2, -205, -191),
  ( 46, '1000000009', '9780000000001', 1,  -32,  -18),
  ( 47, '1000000009', '9780000000024', 1,  -39,  -25),
  ( 48, '1000000009', '9780000000031', 2,  -46,  -32),
  ( 49, '1000000009', '9780000000019', 1,  -53,  -39),
  ( 50, '1000000010', '9780000000026', 2,  -60,  -46),
  ( 51, '1000000010', '9780000000009', 2,  -67,  -53),
  ( 52, '1000000010', '9780000000004', 2,  -74,  -60),
  ( 53, '1000000010', '9780000000014', 3,  -81,  -67),
  ( 54, '1000000010', '9780000000007', 2,  -88,  -74),
  ( 55, '1000000011', '9780000000017', 4,  -95,  -81),
  ( 56, '1000000011', '9780000000025', 1, -102,  -88),
  ( 57, '1000000011', '9780000000012', 1, -109,  -95),
  ( 58, '1000000011', '9780000000015', 1, -116, -102),
  ( 59, '1000000011', '9780000000001', 2, -123, -109),
  ( 60, '1000000013', '9780000000009', 3, -130, -116),
  ( 61, '1000000013', '9780000000010', 3, -137, -123),
  ( 62, '1000000013', '9780000000021', 1, -144, -130),
  ( 63, '1000000013', '9780000000004', 3, -151, -137),
  ( 64, '1000000013', '9780000000018', 2, -158, -144),
  ( 65, '1000000003', '9780000000032', 3, -165, -151),
  ( 66, '1000000003', '9780000000028', 2, -172, -158),
  ( 67, '1000000003', '9780000000019', 2, -179, -165),
  ( 68, '1000000003', '9780000000004', 1, -186, -172),
  ( 69, '1000000005', '9780000000016', 2, -193, -179),
  ( 70, '1000000005', '9780000000010', 4, -200, -186),
  ( 71, '1000000005', '9780000000011', 2, -207, -193),
  ( 72, '1000000005', '9780000000009', 4,  -34,  -20),
  ( 73, '1000000014', '9780000000001', 3,  -41,  -27),
  ( 74, '1000000014', '9780000000005', 1,  -48,  -34),
  ( 75, '1000000014', '9780000000027', 1,  -55,  -41),
  ( 76, '1000000014', '9780000000006', 2,  -62,  -48),
  ( 77, '1000000015', '9780000000001', 4,  -69,  -55),
  ( 78, '1000000015', '9780000000016', 3,  -76,  -62),
  ( 79, '1000000015', '9780000000018', 3,  -83,  -69),
  ( 80, '1000000015', '9780000000002', 2,  -90,  -76),
  ( 81, '1000000016', '9780000000022', 2,  -97,  -83),
  ( 82, '1000000016', '9780000000032', 4, -104,  -90),
  ( 83, '1000000016', '9780000000009', 5, -111,  -97),
  ( 84, '1000000016', '9780000000014', 4, -118, -104),
  ( 85, '1000000017', '9780000000022', 3, -125, -111),
  ( 86, '1000000017', '9780000000026', 3, -132, -118),
  ( 87, '1000000017', '9780000000003', 1, -139, -125),
  ( 88, '1000000017', '9780000000013', 1, -146, -132),
  ( 89, '1000000018', '9780000000031', 3, -153, -139),
  ( 90, '1000000018', '9780000000001', 1, -160, -146),
  ( 91, '1000000018', '9780000000002', 3, -167, -153),
  ( 92, '1000000018', '9780000000006', 3, -174, -160),
  ( 93, '1000000019', '9780000000009', 1, -181, -167),
  ( 94, '1000000019', '9780000000021', 2, -188, -174),
  ( 95, '1000000019', '9780000000017', 5, -195, -181),
  ( 96, '1000000019', '9780000000032', 5, -202, -188),
  ( 97, '1000000020', '9780000000015', 2, -209, -195),
  ( 98, '1000000020', '9780000000003', 2,  -36,  -22),
  ( 99, '1000000020', '9780000000009', 2,  -43,  -29),
  (100, '1000000020', '9780000000005', 2,  -50,  -36)
) AS v (n, documento, isbn, ejemplar, dias_prestamo, dias_esperada)
JOIN usuario u ON u.documento = v.documento
ORDER BY v.n;

-- 4. Devoluciones de los 7 préstamos devueltos de los casos (id del préstamo = n de arriba).
INSERT INTO devolucion (id_prestamo, id_bibliotecario, fecha_devolucion)
SELECT v.id_prestamo,
       (SELECT id FROM usuario WHERE documento = '9000000001'),
       CURRENT_DATE + v.dias_devolucion
FROM (VALUES
  ( 1, -50),
  ( 2, -35),
  ( 3, -20),
  ( 4, -42),
  ( 5, -27),
  ( 6, -10),   -- Santiago devolvió el Quijote 11 días después de la fecha esperada
  (13, -58)
) AS v (id_prestamo, dias_devolucion);

-- 4b. Devoluciones del relleno (préstamos 20 a 100): todos se devolvieron
--     a tiempo, 2 días antes de su fecha esperada.
INSERT INTO devolucion (id_prestamo, id_bibliotecario, fecha_devolucion)
SELECT p.id,
       (SELECT id FROM usuario WHERE documento = '9000000001'),
       p.fecha_esperada_devolucion - 2
FROM prestamo p
WHERE p.id >= 20;

-- Reactivar el trigger si existía antes de la carga
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'validar_prestamo') THEN
        ALTER TABLE prestamo ENABLE TRIGGER validar_prestamo;
    END IF;
END $$;

COMMIT;

-- Resumen de lo cargado: deben salir 100 filas usando la vista prestamo_estado.
SELECT pe.id, u.nombres || ' ' || u.apellidos AS lector, l.titulo,
       pe.fecha_prestamo, pe.fecha_esperada_devolucion, pe.fecha_devolucion, pe.estado
FROM prestamo_estado pe
JOIN usuario u ON u.id = pe.id_lector
JOIN libro   l ON l.isbn = pe.isbn
ORDER BY pe.id;