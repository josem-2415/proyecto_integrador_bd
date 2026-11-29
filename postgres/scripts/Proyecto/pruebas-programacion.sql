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