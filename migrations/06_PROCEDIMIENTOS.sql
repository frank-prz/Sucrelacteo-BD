-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 06 PROCEDIMIENTOS ALMACENADOS
-- Equivale a 06_procedures.sql de MySQL. Requiere PostgreSQL 14+
-- (procedimientos con parámetros OUT).
-- Ejecutar DESPUES de 05_FUNCIONES.sql.
--
-- Cómo se llaman (en PostgreSQL los parámetros OUT se pasan como NULL):
--   CALL sp_registrar_recepcion_leche(1, 1, 500, 4.0, 'SLA101', NULL, NULL, NULL);
--   CALL sp_registrar_control_calidad(65, 3.60, 3.30, 15.5, 'APROBADO', NULL, NULL, NULL);
--   CALL sp_procesar_acopio_integral(3, 3, 'SLA103', 5, 450, 4.1, 3.6, 3.3, 15.2, 'APROBADO', NULL);
-- El CALL devuelve una fila con los valores OUT (en MySQL era el SELECT del final).
--
-- Cambios respecto a MySQL:
--  * SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '...'  ->  RAISE EXCEPTION '...' USING ERRCODE = '45000'
--  * LAST_INSERT_ID() -> INSERT ... RETURNING id INTO variable
--  * START TRANSACTION / COMMIT / ROLLBACK + EXIT HANDLER: un procedimiento de
--    PostgreSQL ya es atómico (si falla algo, se revierte todo lo que hizo). Para
--    "atrapar" el error y devolver un código se usa un bloque BEGIN ... EXCEPTION,
--    que internamente es un SAVEPOINT y revierte solo lo de ese bloque.
--  * SECURITY DEFINER: en MySQL los procedimientos ya corrían con los permisos de
--    su creador; en PostgreSQL hay que pedirlo. Así los roles del DCL solo
--    necesitan EXECUTE y no permisos directos sobre las tablas.
--
-- Criterios de clasificación (el enunciado no da los umbrales):
--   RECHAZADA          : acidez > 18.0 Dornic o prueba de alcohol RECHAZADO
--   EXCELENTE_TIPO_A   : acidez 14.0-17.0, grasa >= 3.5, proteína >= 3.2
--   ESTANDAR_TIPO_B    : acidez 14.0-18.0 y grasa >= 3.2
--   INDUSTRIAL_TIPO_C  : aceptada pero fuera de los rangos anteriores
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- ----------------------------------------------------------------
-- SP-A. Registrar la llegada de leche cruda (báscula)
-- Parámetros del enunciado: p_id_finca, p_id_ruta, p_litros, p_temperatura
-- + p_placa (el vehículo se registra en cada recepción, ya no en la ruta).
--   productor          <- finca
--   conductor y centro <- ruta
--   tanque             <- el del centro con más espacio libre que cubra los litros
-- La recepción queda PENDIENTE hasta que laboratorio emita el dictamen.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_registrar_recepcion_leche(
    IN  p_id_finca            INT,
    IN  p_id_ruta             INT,
    IN  p_litros              NUMERIC(10,2),
    IN  p_temperatura         NUMERIC(4,1),
    IN  p_placa               VARCHAR(10),
    OUT p_id_recepcion_creada INT,
    OUT p_tanque_asignado     INT,
    OUT p_vehiculo_asignado   VARCHAR(10)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_productor INT := NULL;
    v_conductor INT := NULL;
    v_centro    INT := NULL;
    v_tanque    INT := NULL;
BEGIN
    IF p_litros IS NULL OR p_litros <= 0 THEN
        RAISE EXCEPTION 'Error: los litros deben ser mayores que cero' USING ERRCODE = '45000';
    END IF;

    IF p_temperatura IS NULL OR p_temperatura < 1.0 OR p_temperatura > 15.0 THEN
        RAISE EXCEPTION 'Error: la temperatura debe estar entre 1.0 y 15.0 grados C' USING ERRCODE = '45000';
    END IF;

    SELECT producer_id_producer INTO v_productor
      FROM farm WHERE id_farm = p_id_finca LIMIT 1;
    IF v_productor IS NULL THEN
        RAISE EXCEPTION 'Error: la finca indicada no existe' USING ERRCODE = '45000';
    END IF;

    SELECT driver_id_driver, collection_center_id_center
      INTO v_conductor, v_centro
      FROM collection_route WHERE id_route = p_id_ruta LIMIT 1;
    IF v_conductor IS NULL THEN
        RAISE EXCEPTION 'Error: la ruta indicada no existe' USING ERRCODE = '45000';
    END IF;

    IF p_placa IS NULL OR NOT EXISTS (SELECT 1 FROM vehicle WHERE license_plate = p_placa) THEN
        RAISE EXCEPTION 'Error: el vehiculo indicado no existe' USING ERRCODE = '45000';
    END IF;

    SELECT id_tank INTO v_tanque
      FROM storage_tanks
     WHERE collection_center_id_center = v_centro
       AND capacity_liters - current_content_liters >= p_litros
     ORDER BY capacity_liters - current_content_liters DESC
     LIMIT 1;
    IF v_tanque IS NULL THEN
        RAISE EXCEPTION 'Error: ningun tanque del centro tiene capacidad para esos litros' USING ERRCODE = '45000';
    END IF;

    -- Se valida que el vehículo alcance para los litros
    IF NOT EXISTS (SELECT 1 FROM vehicle WHERE license_plate = p_placa AND capacity_liters >= p_litros) THEN
        RAISE EXCEPTION 'Error: el vehiculo no tiene capacidad para esos litros' USING ERRCODE = '45000';
    END IF;

    INSERT INTO milk_reception (
        reception_date, liters_delivered, temperature,
        farm_id_farm, farm_producer_id_producer,
        collection_route_id_route, collection_route_driver_id_driver,
        vehicle_license_plate,
        storage_tanks_id_tank, storage_tanks_collection_center_id_center,
        estado_recepcion
    ) VALUES (
        NOW(), p_litros, p_temperatura,
        p_id_finca, v_productor,
        p_id_ruta, v_conductor,
        p_placa,
        v_tanque, v_centro,
        'PENDIENTE'
    )
    RETURNING id_reception INTO p_id_recepcion_creada;

    p_tanque_asignado   := v_tanque;
    p_vehiculo_asignado := p_placa;
END;
$$;

-- ----------------------------------------------------------------
-- SP-B. Registrar el control de calidad y actualizar la recepción
-- Inserta SIEMPRE el control (trazabilidad, regla 9), también cuando se
-- rechaza. Si es aprobada: estado ACEPTADA + clasificación; si no: RECHAZADA.
-- Al pasar a ACEPTADA el trigger trg_actualizar_contenido_tanque suma los
-- litros al tanque (por eso este procedimiento NO los suma). Si el tanque no
-- tiene cupo, trg_prevenir_sobrecupo_tanque aborta y todo se revierte.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_registrar_control_calidad(
    IN  p_id_recepcion       INT,
    IN  p_grasa              NUMERIC(4,2),
    IN  p_proteina           NUMERIC(4,2),
    IN  p_acidez             NUMERIC(4,1),
    IN  p_prueba_alcohol     VARCHAR(10),
    OUT o_dictamen           VARCHAR(10),
    OUT o_estado_recepcion   VARCHAR(15),
    OUT o_clasificacion_leche VARCHAR(30)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_estado_actual VARCHAR(15) := NULL;
BEGIN
    SELECT estado_recepcion INTO v_estado_actual
      FROM milk_reception WHERE id_reception = p_id_recepcion LIMIT 1;
    IF v_estado_actual IS NULL THEN
        RAISE EXCEPTION 'Error: la recepcion indicada no existe' USING ERRCODE = '45000';
    END IF;
    IF v_estado_actual <> 'PENDIENTE' THEN
        RAISE EXCEPTION 'Error: la recepcion ya fue evaluada' USING ERRCODE = '45000';
    END IF;

    IF p_grasa IS NULL OR p_grasa <= 0 OR p_proteina IS NULL OR p_proteina <= 0 THEN
        RAISE EXCEPTION 'Error: grasa y proteina deben ser mayores que cero' USING ERRCODE = '45000';
    END IF;
    IF p_acidez IS NULL OR p_acidez < 10.0 OR p_acidez > 25.0 THEN
        RAISE EXCEPTION 'Error: la acidez debe estar entre 10.0 y 25.0 grados Dornic' USING ERRCODE = '45000';
    END IF;
    IF p_prueba_alcohol IS NULL OR UPPER(p_prueba_alcohol) NOT IN ('APROBADO','RECHAZADO') THEN
        RAISE EXCEPTION 'Error: la prueba de alcohol debe ser APROBADO o RECHAZADO' USING ERRCODE = '45000';
    END IF;

    IF p_acidez <= 18.0 AND UPPER(p_prueba_alcohol) = 'APROBADO' THEN
        o_dictamen       := 'ACEPTADO';
        o_estado_recepcion := 'ACEPTADA';
        IF p_acidez BETWEEN 14.0 AND 17.0 AND p_grasa >= 3.5 AND p_proteina >= 3.2 THEN
            o_clasificacion_leche := 'EXCELENTE_TIPO_A';
        ELSIF p_acidez BETWEEN 14.0 AND 18.0 AND p_grasa >= 3.2 THEN
            o_clasificacion_leche := 'ESTANDAR_TIPO_B';
        ELSE
            o_clasificacion_leche := 'INDUSTRIAL_TIPO_C';
        END IF;
    ELSE
        o_dictamen            := 'RECHAZADO';
        o_estado_recepcion    := 'RECHAZADA';
        o_clasificacion_leche := 'RECHAZADA';
    END IF;

    INSERT INTO controles_calidad
        (id_recepcion, porcentaje_grasa, porcentaje_proteina, acidez_dornic, prueba_alcohol, resultado_dictamen)
    VALUES
        (p_id_recepcion, p_grasa, p_proteina, p_acidez, UPPER(p_prueba_alcohol), o_dictamen);

    UPDATE milk_reception
       SET estado_recepcion    = o_estado_recepcion,
           clasificacion_leche = o_clasificacion_leche
     WHERE id_reception = p_id_recepcion;
END;
$$;

-- ----------------------------------------------------------------
-- SP-C. Procesamiento integral de acopio
-- Valida, evalúa calidad, registra recepción y control y (si es aceptada)
-- suma los litros al tanque.
-- p_codigo_respuesta:  0 éxito | -1 leche rechazada sanitariamente
--                     -2 tanque sin capacidad | -3 error técnico
-- * Rechazada (-1): SÍ se guarda la recepción RECHAZADA y su control
--   (trazabilidad) pero no se toca el tanque.
-- * Sin capacidad (-2): no se guarda nada.
-- * Error técnico (-3): cualquier error revierte todo lo del bloque.
-- * La recepción se inserta ya con su estado final, por lo que el trigger
--   AFTER UPDATE no se dispara y los litros se suman una sola vez, aquí.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_procesar_acopio_integral(
    IN  p_id_finca          INT,
    IN  p_id_ruta           INT,
    IN  p_placa             VARCHAR(10),
    IN  p_id_tanque         INT,
    IN  p_litros            NUMERIC(10,2),
    IN  p_temperatura       NUMERIC(4,1),
    IN  p_grasa             NUMERIC(4,2),
    IN  p_proteina          NUMERIC(4,2),
    IN  p_acidez            NUMERIC(4,1),
    IN  p_prueba_alcohol    VARCHAR(10),
    OUT p_codigo_respuesta  INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_productor     INT := NULL;
    v_conductor     INT := NULL;
    v_centro_ruta   INT := NULL;
    v_centro_tanque INT := NULL;
    v_disponible    NUMERIC(12,2) := NULL;
    v_dictamen      VARCHAR(10);
    v_estado        VARCHAR(15);
    v_clasificacion VARCHAR(30);
    v_id_recepcion  INT;
BEGIN
    p_codigo_respuesta := 0;

    BEGIN   -- bloque protegido: si algo falla, se revierte y se devuelve -3
        -- Validaciones de parámetros (cualquier RAISE termina en código -3)
        IF p_litros IS NULL OR p_litros <= 0 THEN
            RAISE EXCEPTION 'Litros invalidos' USING ERRCODE = '45000';
        END IF;
        IF p_temperatura IS NULL OR p_temperatura < 1.0 OR p_temperatura > 15.0 THEN
            RAISE EXCEPTION 'Temperatura fuera de rango' USING ERRCODE = '45000';
        END IF;
        IF p_grasa IS NULL OR p_grasa <= 0 OR p_proteina IS NULL OR p_proteina <= 0
           OR p_acidez IS NULL OR p_acidez < 10.0 OR p_acidez > 25.0
           OR p_prueba_alcohol IS NULL OR UPPER(p_prueba_alcohol) NOT IN ('APROBADO','RECHAZADO') THEN
            RAISE EXCEPTION 'Parametros de laboratorio invalidos' USING ERRCODE = '45000';
        END IF;

        SELECT producer_id_producer INTO v_productor
          FROM farm WHERE id_farm = p_id_finca LIMIT 1;
        SELECT driver_id_driver, collection_center_id_center
          INTO v_conductor, v_centro_ruta
          FROM collection_route WHERE id_route = p_id_ruta LIMIT 1;
        IF v_productor IS NULL OR v_conductor IS NULL THEN
            RAISE EXCEPTION 'Finca o ruta inexistente' USING ERRCODE = '45000';
        END IF;
        IF p_placa IS NULL OR NOT EXISTS (
               SELECT 1 FROM vehicle
                WHERE license_plate = p_placa
                  AND capacity_liters >= p_litros
        ) THEN
            RAISE EXCEPTION 'Vehiculo inexistente o con capacidad insuficiente' USING ERRCODE = '45000';
        END IF;

        -- Dictamen sanitario
        IF p_acidez <= 18.0 AND UPPER(p_prueba_alcohol) = 'APROBADO' THEN
            v_dictamen := 'ACEPTADO';
            v_estado   := 'ACEPTADA';
            IF p_acidez BETWEEN 14.0 AND 17.0 AND p_grasa >= 3.5 AND p_proteina >= 3.2 THEN
                v_clasificacion := 'EXCELENTE_TIPO_A';
            ELSIF p_acidez BETWEEN 14.0 AND 18.0 AND p_grasa >= 3.2 THEN
                v_clasificacion := 'ESTANDAR_TIPO_B';
            ELSE
                v_clasificacion := 'INDUSTRIAL_TIPO_C';
            END IF;
        ELSE
            v_dictamen      := 'RECHAZADO';
            v_estado        := 'RECHAZADA';
            v_clasificacion := 'RECHAZADA';
        END IF;

        -- Bloquea la fila del tanque y valida que pertenezca al centro de la ruta
        SELECT collection_center_id_center, capacity_liters - current_content_liters
          INTO v_centro_tanque, v_disponible
          FROM storage_tanks
         WHERE id_tank = p_id_tanque
           AND collection_center_id_center = v_centro_ruta
           FOR UPDATE;

        IF v_centro_tanque IS NULL OR v_centro_tanque <> v_centro_ruta THEN
            RAISE EXCEPTION 'El tanque no existe o no pertenece al centro de la ruta' USING ERRCODE = '45000';
        END IF;

        -- Cupo disponible (solo importa si la leche va a entrar al tanque)
        IF v_dictamen = 'ACEPTADO' AND v_disponible < p_litros THEN
            p_codigo_respuesta := -2;
            RETURN;                      -- aún no se insertó nada
        END IF;

        INSERT INTO milk_reception (
            reception_date, liters_delivered, temperature,
            farm_id_farm, farm_producer_id_producer,
            collection_route_id_route, collection_route_driver_id_driver,
            vehicle_license_plate,
            storage_tanks_id_tank, storage_tanks_collection_center_id_center,
            estado_recepcion, clasificacion_leche
        ) VALUES (
            NOW(), p_litros, p_temperatura,
            p_id_finca, v_productor,
            p_id_ruta, v_conductor,
            p_placa,
            p_id_tanque, v_centro_tanque,
            v_estado, v_clasificacion
        )
        RETURNING id_reception INTO v_id_recepcion;

        INSERT INTO controles_calidad
            (id_recepcion, porcentaje_grasa, porcentaje_proteina, acidez_dornic, prueba_alcohol, resultado_dictamen)
        VALUES
            (v_id_recepcion, p_grasa, p_proteina, p_acidez, UPPER(p_prueba_alcohol), v_dictamen);

        IF v_dictamen = 'ACEPTADO' THEN
            UPDATE storage_tanks
               SET current_content_liters = current_content_liters + p_litros
             WHERE id_tank = p_id_tanque
               AND collection_center_id_center = v_centro_tanque;
            p_codigo_respuesta := 0;
        ELSE
            p_codigo_respuesta := -1;
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            -- lo hecho dentro del bloque BEGIN ... EXCEPTION se revierte solo
            p_codigo_respuesta := -3;
    END;
END;
$$;

-- ================================================================
-- PROCEDIMIENTOS ADICIONALES
-- ================================================================

-- Crear un pedido (estado en inglés, igual que el DEFAULT de customer_order)
CREATE OR REPLACE PROCEDURE sp_crear_pedido(
    IN  p_cliente          INT,
    IN  p_total            NUMERIC(14,2),
    OUT p_id_pedido_creado INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = sucre_lacteo, mydb, public
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM customer WHERE id_customer = p_cliente) THEN
        RAISE EXCEPTION 'El cliente no existe' USING ERRCODE = '45000';
    END IF;
    IF p_total IS NULL OR p_total <= 0 THEN
        RAISE EXCEPTION 'El total debe ser mayor que cero' USING ERRCODE = '45000';
    END IF;

    INSERT INTO customer_order (order_date, order_status, total, customer_id_customer)
    VALUES (NOW(), 'PENDING', p_total, p_cliente)
    RETURNING id_order INTO p_id_pedido_creado;
END;
$$;

-- Registrar un producto procesado (regla 6: debe pertenecer a un lote).
-- Regla 4: solo si el lote tiene al menos una entrega ACEPTADA asociada.
CREATE OR REPLACE PROCEDURE sp_registrar_producto(
    IN  p_nombre               VARCHAR(100),
    IN  p_cantidad_producida   NUMERIC(10,2),
    IN  p_cantidad_disponible  NUMERIC(10,2),
    IN  p_lote                 INT,
    OUT p_id_producto_creado   INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_tanque INT := NULL;
    v_centro INT := NULL;
BEGIN
    IF p_cantidad_producida <= 0 OR p_cantidad_disponible < 0
       OR p_cantidad_disponible > p_cantidad_producida THEN
        RAISE EXCEPTION 'Las cantidades del producto no son validas' USING ERRCODE = '45000';
    END IF;

    SELECT storage_tanks_id_tank, storage_tanks_collection_center_id_center
      INTO v_tanque, v_centro
      FROM production_batches WHERE id_batch = p_lote LIMIT 1;
    IF v_tanque IS NULL THEN
        RAISE EXCEPTION 'El lote indicado no existe' USING ERRCODE = '45000';
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM lote_recepcion lr
          INNER JOIN milk_reception r ON r.id_reception = lr.id_recepcion
         WHERE lr.id_lote = p_lote AND r.estado_recepcion = 'ACEPTADA'
    ) THEN
        RAISE EXCEPTION 'El lote no tiene entregas aceptadas asociadas' USING ERRCODE = '45000';
    END IF;

    INSERT INTO processed_products (
        product_name, produced_quantity_kg, available_quantity_kg,
        production_batches_id_batch,
        production_batches_storage_tanks_id_tank,
        production_batches_storage_tanks_collection_center_id_center
    ) VALUES (
        p_nombre, p_cantidad_producida, p_cantidad_disponible,
        p_lote, v_tanque, v_centro
    )
    RETURNING id_products INTO p_id_producto_creado;
END;
$$;

-- Listado de procedimientos y funciones creados
SELECT routine_type, routine_name
FROM information_schema.routines
WHERE routine_schema = 'sucre_lacteo'
ORDER BY routine_type, routine_name;
