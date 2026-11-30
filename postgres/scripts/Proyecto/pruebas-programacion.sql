-- ============================================================================
-- pruebas-programacion.sql · Hito 4 (Sesión 22, Parte B)
-- Batería de pruebas: registrar_prestamo
-- ============================================================================
\set ON_ERROR_STOP off
SET search_path TO biblioteca, public;

\echo '=================================================================='
\echo 'BATERÍA DE PRUEBAS: PROCEDIMIENTO registrar_prestamo'
\echo '=================================================================='

-- ----------------------------------------------------------------------------
-- Prueba 1: Lector inexistente (Debe fallar)
-- ----------------------------------------------------------------------------
\echo '>>> Prueba 1: Lector inexistente (esperado: ERROR lector no existe)'
CALL registrar_prestamo('1000000099', '9780000000001', '9000000001');

-- ----------------------------------------------------------------------------
-- Prueba 2: Bibliotecario con rol incorrecto o inexistente (Debe fallar)
-- Santiago (1000000002) es lector, no bibliotecario
-- ----------------------------------------------------------------------------
\echo '>>> Prueba 2: Usuario sin rol bibliotecario (esperado: ERROR rol bibliotecario)'
CALL registrar_prestamo('1000000001', '9780000000001', '1000000002');

-- ----------------------------------------------------------------------------
-- Prueba 3: Libro inexistente en catálogo (Debe fallar)
-- ----------------------------------------------------------------------------
\echo '>>> Prueba 3: Libro inexistente (esperado: ERROR no existe en catálogo)'
CALL registrar_prestamo('1000000001', '9999999999999', '9000000001');

-- ----------------------------------------------------------------------------
-- Prueba 4: Regla 3.2 - Lector con préstamos en mora (Debe fallar)
-- Camila (1000000005) tiene el préstamo #12 de Pedro Páramo vencido hace 2 días
-- ----------------------------------------------------------------------------
\echo '>>> Prueba 4: Lector con mora (esperado: ERROR lector tiene préstamos en mora)'
CALL registrar_prestamo('1000000005', '9780000000001', '9000000001');

-- ----------------------------------------------------------------------------
-- Prueba 5: Préstamos válidos para Mariana (1000000001) - Acumulación hasta el límite
-- Mariana está al día (0 mora y 0 préstamos abiertos)
-- ----------------------------------------------------------------------------
\echo '>>> Prueba 5a: Primer préstamo de Mariana (esperado: ÉXITO)'
CALL registrar_prestamo('1000000001', '9780000000002', '9000000001');

\echo '>>> Prueba 5b: Segundo préstamo de Mariana (esperado: ÉXITO)'
CALL registrar_prestamo('1000000001', '9780000000003', '9000000001');

\echo '>>> Prueba 5c: Tercer préstamo de Mariana - Llega justo a 3 (esperado: ÉXITO)'
CALL registrar_prestamo('1000000001', '9780000000004', '9000000001');

-- ----------------------------------------------------------------------------
-- Prueba 6: Regla 3.2 - Superar el límite de 3 préstamos activos (Debe fallar)
-- Mariana intenta pedir un 4to libro teniendo ya 3 abiertos
-- ----------------------------------------------------------------------------
\echo '>>> Prueba 6: Lector supera límite de 3 (esperado: ERROR ya tiene 3 préstamos activos)'
CALL registrar_prestamo('1000000001', '9780000000006', '9000000001');

\echo '=================================================================='
\echo 'BATERÍA DE PRUEBAS: PROCEDIMIENTO registrar_devolucion'
\echo '=================================================================='

-- Se usa el préstamo #12 de Camila (1000000005): Pedro Páramo, ejemplar 1,
-- abierto y vencido hace 2 días según datos-prueba.sql.
-- Los casos que fallan van primero, para que el #12 siga abierto hasta la Prueba D3.

-- ----------------------------------------------------------------------------
-- Prueba D1: Regla 3.2 - La devolución la registra el bibliotecario (Debe fallar)
-- Santiago (1000000002) es lector, no bibliotecario
-- ----------------------------------------------------------------------------
\echo '>>> Prueba D1: Usuario sin rol bibliotecario (esperado: ERROR El bibliotecario con documento 1000000002 no existe, está inactivo o no tiene rol de bibliotecario)'
CALL registrar_devolucion(12, '1000000002');

-- ----------------------------------------------------------------------------
-- Prueba D2: El préstamo debe existir (Debe fallar)
-- ----------------------------------------------------------------------------
\echo '>>> Prueba D2: Préstamo inexistente (esperado: ERROR El préstamo 99999 no existe)'
CALL registrar_devolucion(99999, '9000000001');

-- ----------------------------------------------------------------------------
-- Prueba D3: Sección 3.1 - Devolución válida de un préstamo en mora (Debe pasar)
-- Se consulta el estado antes y después: el préstamo pasa de 'en_mora' a
-- 'devuelto' y la copia de 'prestado' a 'disponible', sin ningún UPDATE.
-- ----------------------------------------------------------------------------
\echo '>>> Prueba D3 (antes): estado del préstamo 12 y de su copia (esperado: en_mora / prestado)'
SELECT pe.id, pe.estado AS estado_prestamo, ee.estado AS estado_ejemplar
FROM prestamo_estado pe
JOIN ejemplar_estado ee ON ee.isbn = pe.isbn AND ee.numero_ejemplar = pe.numero_ejemplar
WHERE pe.id = 12;

\echo '>>> Prueba D3: Camila devuelve Pedro Páramo (esperado: ÉXITO, NOTICE devuelto con 2 días de retraso)'
CALL registrar_devolucion(12, '9000000001');

\echo '>>> Prueba D3 (después): estado del préstamo 12 y de su copia (esperado: devuelto / disponible)'
SELECT pe.id, pe.estado AS estado_prestamo, ee.estado AS estado_ejemplar
FROM prestamo_estado pe
JOIN ejemplar_estado ee ON ee.isbn = pe.isbn AND ee.numero_ejemplar = pe.numero_ejemplar
WHERE pe.id = 12;

-- ----------------------------------------------------------------------------
-- Prueba D4: Un préstamo solo se devuelve una vez (Debe fallar)
-- El #12 se acaba de devolver en la Prueba D3
-- ----------------------------------------------------------------------------
\echo '>>> Prueba D4: Devolver otra vez el préstamo 12 (esperado: ERROR El préstamo 12 ya fue devuelto)'
CALL registrar_devolucion(12, '9000000001');
