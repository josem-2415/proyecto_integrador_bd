-- ============================================================================
-- programacion.sql · Hito 4 (Sesión 22, Parte B)
-- Lógica de negocio en la base de datos: Procedimientos y Triggers
-- ============================================================================

\set ON_ERROR_STOP on
SET search_path TO biblioteca, public;

-- ============================================================================
-- PROCEDIMIENTO ALMACENADO: registrar_prestamo
-- ============================================================================
-- Caso de uso:
--   Modela la transacción atómica de entrega de un libro en el mostrador de
--   la biblioteca, validando la integridad del negocio antes de registrarlo.
--
-- Reglas del Documento del Proyecto que implementa:
--   1. Sección 3.1 (Alcance Funcional - Préstamos):
--      "Registrar el préstamo de un libro a un lector, respetando las reglas de
--      negocio de la sección 3.2."
--   2. Sección 3.2 (Reglas de Negocio - Plazo estándar):
--      "El plazo estándar de préstamo es de 14 días desde la fecha de entrega."
--      -> Se asigna automáticamente: fecha_esperada = CURRENT_DATE + 14.
--   3. Sección 3.2 (Reglas de Negocio - Límite de préstamos):
--      "Un lector tiene un máximo de 3 préstamos activos simultáneos."
--      -> Valida que los préstamos sin devolución del lector sean estrictamente < 3.
--   4. Sección 3.2 (Reglas de Negocio - Bloqueo por mora):
--      "Un lector con al menos un préstamo en mora no puede solicitar nuevos préstamos
--      hasta ponerse al día."
--      -> Valida que el lector no tenga préstamos abiertos con fecha_esperada < CURRENT_DATE.
--   5. Sección 3.2 (Reglas de Negocio - Flujo de mostrador y roles):
--      "El registro de un préstamo o devolución lo realiza el bibliotecario."
--      -> Exige y valida que el bibliotecario y el lector posean sus roles respectivos y estén activos.
--   6. Sección 3.1 (Disponibilidad de inventario):
--      Garantiza que la copia física asignada esté activa (no de baja) y no tenga
--      ningún préstamo abierto en curso.
--
-- Justificación del mecanismo (S21, Sección 8):
--   Se elige un PROCEDIMIENTO porque encapsula un caso de uso completo y atómico
--   del usuario. Si cualquiera de las validaciones falla, se interrumpe con RAISE
--   EXCEPTION, provocando el ROLLBACK automático de toda la transacción y evitando
--   estados inconsistentes o préstamos a medio registrar.
--
-- Parámetros de entrada:
--   * p_documento_lector        (varchar): Documento del usuario con rol 'lector'.
--   * p_isbn                    (varchar): ISBN del libro solicitado en catálogo.
--   * p_documento_bibliotecario (varchar): Documento del funcionario que autoriza.
-- ============================================================================
CREATE OR REPLACE PROCEDURE registrar_prestamo( -- Crea o remplaza el procedimiento 
    p_documento_lector        varchar, --Declaramos las variables de entrada
    p_isbn                    varchar,
    p_documento_bibliotecario varchar
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_lector         integer; --Declaramos las variables Internas
    v_id_bibliotecario  integer;
    v_numero_ejemplar   integer;
    v_id_prestamo       integer;
BEGIN
    -- 1. Validar que el lector exista y tenga el rol correspondiente
    SELECT u.id INTO v_id_lector
    FROM usuario u
    JOIN rol r ON r.id = u.id_rol
    WHERE u.documento = p_documento_lector AND r.nombre = 'lector' AND u.activo = true;

    IF v_id_lector IS NULL THEN --Si el id del lector esta vacia entonces 
        RAISE EXCEPTION 'El lector con documento % no existe, está inactivo o no tiene rol de lector', p_documento_lector;
    END IF;

    -- 2. Validar que el bibliotecario exista y tenga el rol correspondiente
    SELECT u.id INTO v_id_bibliotecario
    FROM usuario u
    JOIN rol r ON r.id = u.id_rol
    WHERE u.documento = p_documento_bibliotecario AND r.nombre = 'bibliotecario' AND u.activo = true;

    IF v_id_bibliotecario IS NULL THEN --Si el bibliotecario no existe entonces 
        RAISE EXCEPTION 'El bibliotecario con documento % no existe, está inactivo o no tiene rol de bibliotecario', p_documento_bibliotecario;
    END IF;

    -- 3. Regla 3.2: Un lector con préstamos en mora no puede pedir prestado
    IF EXISTS (
        SELECT 1
        FROM prestamo p
        WHERE p.id_lector = v_id_lector
          AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p.id)
          AND p.fecha_esperada_devolucion < CURRENT_DATE
    ) THEN --Si el lector no ah devolvido el libro y la fecha de devoluvion es menor a la fecha actual entonces 
        RAISE EXCEPTION 'El lector % tiene préstamos en mora', p_documento_lector;
    END IF;

    -- 4. Regla 3.2: Máximo 3 préstamos activos simultáneos
    IF (
        SELECT count(*)
        FROM prestamo p
        WHERE p.id_lector = v_id_lector
          AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p.id) -- Contamos cuantos prestamos tiene un lector donde estos no esten devueltos 
    ) >= 3 THEN  --Si tiene 3 o mas prestamos entonces
        RAISE EXCEPTION 'El lector % ya tiene 3 préstamos activos', p_documento_lector;
    END IF;

    -- 5. Buscar una copia física disponible del libro solicitado
    SELECT e.numero_ejemplar INTO v_numero_ejemplar
    FROM ejemplar e
    JOIN libro l ON l.isbn = e.isbn
    WHERE e.isbn = p_isbn
      AND e.activo = true
      AND l.activo = true
      AND NOT EXISTS (
          SELECT 1 FROM prestamo p
          WHERE p.isbn = e.isbn
            AND p.numero_ejemplar = e.numero_ejemplar -- No haya un prestamo abierto para esa copia 
            AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p.id) --No hay una debolucion 
      )
    ORDER BY e.numero_ejemplar ASC
    LIMIT 1; --Si hay varias copias libres toma la primera en orden numerico 

    IF v_numero_ejemplar IS NULL THEN -- Si todas las copias estan prestadas entonces 
        RAISE EXCEPTION 'No hay ejemplares disponibles del libro %', p_isbn;
    END IF;

    -- 6. Insertar el préstamo con plazo fijo de 14 días
    INSERT INTO prestamo (
        id_lector,
        isbn,
        numero_ejemplar,
        id_bibliotecario,
        fecha_prestamo,
        fecha_esperada_devolucion
    )
    VALUES (
        v_id_lector,
        p_isbn,
        v_numero_ejemplar,
        v_id_bibliotecario,
        CURRENT_DATE,
        CURRENT_DATE + 14 --Aplicamos la regla de 14 dias para la devolucion
    )
    RETURNING id INTO v_id_prestamo; --Devuelve el id del pretamo y lo guarda en la variable interna

    RAISE NOTICE 'Préstamo % registrado: ejemplar %, devolver el %', --Genera un mensaje de prestamo registado con los datos
        v_id_prestamo, v_numero_ejemplar, CURRENT_DATE + 14;
END;
$$;

-- ============================================================================
-- PROCEDIMIENTO ALMACENADO: registrar_devolucion
-- ============================================================================
-- Caso de uso:
--   El lector entrega el libro en el mostrador y el bibliotecario registra la
--   devolución del préstamo.
--
-- Reglas del Documento del Proyecto que implementa:
--   1. Sección 3.1 (Alcance Funcional - Devoluciones):
--      "Registrar la devolución de un libro, actualizando disponibilidad y, si
--      aplica, el estado de mora del préstamo."
--      -> Desde el Hito 3 la disponibilidad y la mora no se guardan en columnas:
--         las calculan las vistas ejemplar_estado y prestamo_estado a partir de
--         la tabla devolucion. Al insertar la devolución, la copia pasa sola a
--         'disponible' y el préstamo a 'devuelto' (sin UPDATE adicional).
--   2. Sección 3.2 (Reglas de Negocio - Flujo de mostrador y roles):
--      "El registro de un préstamo o devolución lo realiza el bibliotecario."
--      -> Valida que el bibliotecario exista, esté activo y tenga ese rol.
--   3. Un préstamo solo se devuelve una vez:
--      -> Valida que el préstamo exista y que no tenga ya una devolución.
--
-- Justificación del mecanismo (S21, Sección 8):
--   Es un caso de uso completo del mostrador, igual que registrar_prestamo.
--   Si una validación falla, RAISE EXCEPTION deshace toda la operación.
--   Se basa en el registrar_devolucion de la demo S21 (sección 5.1), adaptado
--   a nuestro esquema, donde la devolución es una fila en la tabla devolucion.
--
-- Parámetros de entrada:
--   * p_id_prestamo             (integer): Id del préstamo que se devuelve.
--   * p_documento_bibliotecario (varchar): Documento del funcionario que la registra.
-- ============================================================================
CREATE OR REPLACE PROCEDURE registrar_devolucion(
    p_id_prestamo             integer,
    p_documento_bibliotecario varchar
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_bibliotecario  integer;
    v_fecha_esperada    date;
BEGIN
    -- 1. Validar que el bibliotecario exista y tenga el rol correspondiente
    SELECT u.id INTO v_id_bibliotecario
    FROM usuario u
    JOIN rol r ON r.id = u.id_rol
    WHERE u.documento = p_documento_bibliotecario AND r.nombre = 'bibliotecario' AND u.activo = true;

    IF v_id_bibliotecario IS NULL THEN
        RAISE EXCEPTION 'El bibliotecario con documento % no existe, está inactivo o no tiene rol de bibliotecario', p_documento_bibliotecario;
    END IF;

    -- 2. Validar que el préstamo exista (y guardar su fecha esperada)
    SELECT p.fecha_esperada_devolucion INTO v_fecha_esperada
    FROM prestamo p
    WHERE p.id = p_id_prestamo;

    IF NOT FOUND THEN -- FOUND es falso si el SELECT no encontró ninguna fila
        RAISE EXCEPTION 'El préstamo % no existe', p_id_prestamo;
    END IF;

    -- 3. Validar que el préstamo no haya sido devuelto antes
    IF EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p_id_prestamo) THEN
        RAISE EXCEPTION 'El préstamo % ya fue devuelto', p_id_prestamo;
    END IF;

    -- 4. Registrar la devolución con la fecha de hoy
    INSERT INTO devolucion (id_prestamo, id_bibliotecario, fecha_devolucion)
    VALUES (p_id_prestamo, v_id_bibliotecario, CURRENT_DATE);

    -- 5. Informar si se devolvió a tiempo o con retraso (mora)
    IF CURRENT_DATE > v_fecha_esperada THEN
        RAISE NOTICE 'Préstamo % devuelto con % días de retraso (estaba en mora)',
            p_id_prestamo, CURRENT_DATE - v_fecha_esperada;
    ELSE
        RAISE NOTICE 'Préstamo % devuelto a tiempo', p_id_prestamo;
    END IF;
END;
$$;



-- ============================================================================
-- TRIGGER BEFORE INSERT: validar_prestamo (sobre tabla prestamo)
-- ============================================================================
-- Reglas del Documento del Proyecto que implementa:
--   * Sección 3.2: Máximo 3 préstamos activos simultáneos por lector.
--   * Sección 3.2: Un lector con préstamos en mora no puede solicitar nuevos
--     préstamos hasta ponerse al día.
--   * Sección 3.2: El préstamo se asocia a un lector activo y a una copia
--     física activa y disponible (sin préstamo abierto).
--
-- Justificación del mecanismo (S21, Sección 8):
--   Actúa como última línea de defensa en la base de datos ante INSERT
--   directos sobre prestamo (fuera de registrar_prestamo), ya que una
--   restricción CHECK o FK no puede consultar otras filas ni contar préstamos
--   abiertos ni evaluar mora.
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_validar_prestamo()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_es_lector_activo  boolean;
    v_tiene_mora        boolean;
    v_prestamos_abiertos integer;
    v_copia_valida      boolean;
    v_copia_ocupada     boolean;
BEGIN
    -- 1. Verificar que NEW.id_lector corresponda a un usuario activo con rol 'lector'
    SELECT EXISTS (
        SELECT 1
        FROM usuario u
        JOIN rol r ON r.id = u.id_rol
        WHERE u.id = NEW.id_lector
          AND r.nombre = 'lector'
          AND u.activo = true
    ) INTO v_es_lector_activo;

    IF NOT v_es_lector_activo THEN
        RAISE EXCEPTION 'El usuario % no existe, está inactivo o no tiene rol de lector', NEW.id_lector;
    END IF;

    -- 2. Verificar que el lector no tenga préstamos abiertos en mora
    SELECT EXISTS (
        SELECT 1
        FROM prestamo p
        WHERE p.id_lector = NEW.id_lector
          AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p.id)
          AND p.fecha_esperada_devolucion < CURRENT_DATE
    ) INTO v_tiene_mora;

    IF v_tiene_mora THEN
        RAISE EXCEPTION 'El lector % tiene préstamos en mora y no puede recibir nuevos préstamos', NEW.id_lector;
    END IF;

    -- 3. Verificar que el lector no supere el máximo de 3 préstamos activos simultáneos
    SELECT count(*)
    INTO v_prestamos_abiertos
    FROM prestamo p
    WHERE p.id_lector = NEW.id_lector
      AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p.id);

    IF v_prestamos_abiertos >= 3 THEN
        RAISE EXCEPTION 'El lector % ya alcanzó el límite de 3 préstamos activos', NEW.id_lector;
    END IF;

    -- 4. Verificar que la copia física y el libro existan y estén activos
    SELECT EXISTS (
        SELECT 1
        FROM ejemplar e
        JOIN libro l ON l.isbn = e.isbn
        WHERE e.isbn = NEW.isbn
          AND e.numero_ejemplar = NEW.numero_ejemplar
          AND e.activo = true
          AND l.activo = true
    ) INTO v_copia_valida;

    IF NOT v_copia_valida THEN
        RAISE EXCEPTION 'El ejemplar % copia % no existe o está inactivo/dado de baja',
            NEW.isbn, NEW.numero_ejemplar;
    END IF;

    -- 5. Verificar que la copia no tenga ya un préstamo abierto
    SELECT EXISTS (
        SELECT 1
        FROM prestamo p
        WHERE p.isbn = NEW.isbn
          AND p.numero_ejemplar = NEW.numero_ejemplar
          AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d.id_prestamo = p.id)
    ) INTO v_copia_ocupada;

    IF v_copia_ocupada THEN
        RAISE EXCEPTION 'El ejemplar % copia % ya tiene un préstamo abierto',
            NEW.isbn, NEW.numero_ejemplar;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS validar_prestamo ON prestamo;

CREATE TRIGGER validar_prestamo
BEFORE INSERT ON prestamo
FOR EACH ROW
EXECUTE FUNCTION fn_validar_prestamo();