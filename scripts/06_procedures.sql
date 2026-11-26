-- ================================================================
-- SUCRE_LACTEO - PROCEDIMIENTOS ALMACENADOS  [VERSION ESQUEMA EN]
-- Ejecutar despues de 05_functions.sql (sp_procesar_acopio_integral usa
-- fn_capacidad_disponible_tanque). Los CALL de ejemplo estan en
-- 10_PRUEBAS.sql para que este archivo no modifique datos.
--
-- Criterios de clasificacion usados (el enunciado no da los umbrales):
--   RECHAZADA          : acidez > 18.0 Dornic o prueba de alcohol RECHAZADO
--   EXCELENTE_TIPO_A   : acidez 14.0-17.0, grasa >= 3.5, proteina >= 3.2
--   ESTANDAR_TIPO_B    : acidez 14.0-18.0 y grasa >= 3.2
--   INDUSTRIAL_TIPO_C  : aceptada pero fuera de los rangos anteriores
-- ================================================================
USE sucre_lacteo;

-- ----------------------------------------------------------------
-- SP-A. Registrar la llegada de leche cruda (bascula)
-- Parametros del enunciado: p_id_finca, p_id_ruta, p_litros, p_temperatura.
-- *** CAMBIO POR EL ESQUEMA NUEVO ***
-- Antes el vehiculo se deducia de la ruta (rutas_recoleccion.vehiculo_placa).
-- En el esquema actual collection_route YA NO tiene vehiculo: la placa se
-- registra en cada recepcion (milk_reception.vehicle_license_plate). Por eso
-- se agrega un quinto parametro, p_placa, al FINAL (los cuatro del
-- enunciado conservan su orden). El resto se deduce:
--   productor          <- finca
--   conductor y centro <- ruta
--   tanque             <- el del centro con mas espacio libre que cubra los litros
-- La recepcion queda PENDIENTE hasta que laboratorio emita el dictamen.
-- ----------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_registrar_recepcion_leche;
DELIMITER //
CREATE PROCEDURE sp_registrar_recepcion_leche(
    IN p_id_finca    INT,
    IN p_id_ruta     INT,
    IN p_litros      DECIMAL(10,2),
    IN p_temperatura DECIMAL(4,1),
    IN p_placa       VARCHAR(10)
)
BEGIN
    DECLARE v_productor INT DEFAULT NULL;
    DECLARE v_conductor INT DEFAULT NULL;
    DECLARE v_centro    INT DEFAULT NULL;
    DECLARE v_tanque    INT DEFAULT NULL;

    IF p_litros IS NULL OR p_litros <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: los litros deben ser mayores que cero';
    END IF;

    IF p_temperatura IS NULL OR p_temperatura < 1.0 OR p_temperatura > 15.0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la temperatura debe estar entre 1.0 y 15.0 grados C';
    END IF;

    SELECT producer_id_producer INTO v_productor
      FROM Farm WHERE id_farm = p_id_finca LIMIT 1;
    IF v_productor IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la finca indicada no existe';
    END IF;

    SELECT driver_id_driver, collection_center_id_center
      INTO v_conductor, v_centro
      FROM collection_route WHERE id_route = p_id_ruta LIMIT 1;
    IF v_conductor IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la ruta indicada no existe';
    END IF;

    IF p_placa IS NULL OR NOT EXISTS (SELECT 1 FROM vehicle WHERE license_plate = p_placa) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: el vehiculo indicado no existe';
    END IF;

    SELECT id_tank INTO v_tanque
      FROM storage_tanks
     WHERE collection_center_id_center = v_centro
       AND capacity_liters - current_content_liters >= p_litros
     ORDER BY capacity_liters - current_content_liters DESC
     LIMIT 1;
    IF v_tanque IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: ningun tanque del centro tiene capacidad para esos litros';
    END IF;

    -- Se valida que el vehiculo alcance para los litros
    IF NOT EXISTS (SELECT 1 FROM vehicle WHERE license_plate = p_placa AND capacity_liters >= p_litros) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: el vehiculo no tiene capacidad para esos litros';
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
    );

    SELECT LAST_INSERT_ID() AS id_recepcion_creada,
           v_tanque         AS tanque_asignado,
           p_placa          AS vehiculo_asignado;
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- SP-B. Registrar el control de calidad y actualizar la recepcion
-- Inserta SIEMPRE el control (trazabilidad, regla 9), tambien cuando se
-- rechaza. Si es aprobada: estado ACEPTADA + clasificacion; si no:
-- RECHAZADA. Al pasar a ACEPTADA el trigger
-- trg_actualizar_contenido_tanque suma los litros al tanque (por eso
-- este procedimiento NO los suma). Si el tanque no tiene cupo, el
-- trigger trg_prevenir_sobrecupo_tanque aborta y todo se revierte.
-- ----------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_registrar_control_calidad;
DELIMITER //
CREATE PROCEDURE sp_registrar_control_calidad(
    IN p_id_recepcion  INT,
    IN p_grasa         DECIMAL(4,2),
    IN p_proteina      DECIMAL(4,2),
    IN p_acidez        DECIMAL(4,1),
    IN p_prueba_alcohol VARCHAR(10)
)
BEGIN
    DECLARE v_estado_actual VARCHAR(15) DEFAULT NULL;
    DECLARE v_dictamen      VARCHAR(10);
    DECLARE v_estado        VARCHAR(15);
    DECLARE v_clasificacion VARCHAR(30);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SELECT estado_recepcion INTO v_estado_actual
      FROM milk_reception WHERE id_reception = p_id_recepcion LIMIT 1;
    IF v_estado_actual IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la recepcion indicada no existe';
    END IF;
    IF v_estado_actual <> 'PENDIENTE' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la recepcion ya fue evaluada';
    END IF;

    IF p_grasa IS NULL OR p_grasa <= 0 OR p_proteina IS NULL OR p_proteina <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: grasa y proteina deben ser mayores que cero';
    END IF;
    IF p_acidez IS NULL OR p_acidez < 10.0 OR p_acidez > 25.0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la acidez debe estar entre 10.0 y 25.0 grados Dornic';
    END IF;
    IF p_prueba_alcohol IS NULL OR UPPER(p_prueba_alcohol) NOT IN ('APROBADO','RECHAZADO') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: la prueba de alcohol debe ser APROBADO o RECHAZADO';
    END IF;

    IF p_acidez <= 18.0 AND UPPER(p_prueba_alcohol) = 'APROBADO' THEN
        SET v_dictamen = 'ACEPTADO';
        SET v_estado   = 'ACEPTADA';
        IF p_acidez BETWEEN 14.0 AND 17.0 AND p_grasa >= 3.5 AND p_proteina >= 3.2 THEN
            SET v_clasificacion = 'EXCELENTE_TIPO_A';
        ELSEIF p_acidez BETWEEN 14.0 AND 18.0 AND p_grasa >= 3.2 THEN
            SET v_clasificacion = 'ESTANDAR_TIPO_B';
        ELSE
            SET v_clasificacion = 'INDUSTRIAL_TIPO_C';
        END IF;
    ELSE
        SET v_dictamen      = 'RECHAZADO';
        SET v_estado        = 'RECHAZADA';
        SET v_clasificacion = 'RECHAZADA';
    END IF;

    START TRANSACTION;

    INSERT INTO controles_calidad
        (id_recepcion, porcentaje_grasa, porcentaje_proteina, acidez_dornic, prueba_alcohol, resultado_dictamen)
    VALUES
        (p_id_recepcion, p_grasa, p_proteina, p_acidez, UPPER(p_prueba_alcohol), v_dictamen);

    UPDATE milk_reception
       SET estado_recepcion    = v_estado,
           clasificacion_leche = v_clasificacion
     WHERE id_reception = p_id_recepcion;

    COMMIT;

    SELECT p_id_recepcion AS id_recepcion, v_dictamen AS dictamen,
           v_estado AS estado_recepcion, v_clasificacion AS clasificacion_leche;
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- SP-C. Procesamiento integral de acopio
-- Transaccion interna: valida, evalua calidad, registra recepcion y
-- control y (si es aceptada) suma los litros al tanque.
-- p_codigo_respuesta:  0 exito | -1 leche rechazada sanitariamente
--                     -2 tanque sin capacidad | -3 error tecnico
-- * Rechazada (-1): SI se guarda la recepcion RECHAZADA y su control
--   (trazabilidad) pero no se toca el tanque.
-- * Sin capacidad (-2): no se guarda nada (ROLLBACK).
-- * La recepcion se inserta ya con su estado final, por lo que el
--   trigger AFTER UPDATE no se dispara y los litros se suman una sola
--   vez, de forma explicita, en este procedimiento.
-- ----------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_procesar_acopio_integral;
DELIMITER //
CREATE PROCEDURE sp_procesar_acopio_integral(
    IN  p_id_finca       INT,
    IN  p_id_ruta        INT,
    IN  p_placa          VARCHAR(10),
    IN  p_id_tanque      INT,
    IN  p_litros         DECIMAL(10,2),
    IN  p_temperatura    DECIMAL(4,1),
    IN  p_grasa          DECIMAL(4,2),
    IN  p_proteina       DECIMAL(4,2),
    IN  p_acidez         DECIMAL(4,1),
    IN  p_prueba_alcohol VARCHAR(10),
    OUT p_codigo_respuesta INT
)
main_block: BEGIN
    DECLARE v_productor     INT DEFAULT NULL;
    DECLARE v_conductor     INT DEFAULT NULL;
    DECLARE v_centro_ruta   INT DEFAULT NULL;
    DECLARE v_centro_tanque INT DEFAULT NULL;
    DECLARE v_disponible    DECIMAL(12,2) DEFAULT NULL;
    DECLARE v_dictamen      VARCHAR(10);
    DECLARE v_estado        VARCHAR(15);
    DECLARE v_clasificacion VARCHAR(30);
    DECLARE v_id_recepcion  INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_respuesta = -3;
    END;

    SET p_codigo_respuesta = 0;

    -- Validaciones de parametros (cualquier SIGNAL termina en codigo -3)
    IF p_litros IS NULL OR p_litros <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Litros invalidos';
    END IF;
    IF p_temperatura IS NULL OR p_temperatura < 1.0 OR p_temperatura > 15.0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Temperatura fuera de rango';
    END IF;
    IF p_grasa IS NULL OR p_grasa <= 0 OR p_proteina IS NULL OR p_proteina <= 0
       OR p_acidez IS NULL OR p_acidez < 10.0 OR p_acidez > 25.0
       OR p_prueba_alcohol IS NULL OR UPPER(p_prueba_alcohol) NOT IN ('APROBADO','RECHAZADO') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Parametros de laboratorio invalidos';
    END IF;

    SELECT producer_id_producer INTO v_productor
      FROM Farm WHERE id_farm = p_id_finca LIMIT 1;
    SELECT driver_id_driver, collection_center_id_center
      INTO v_conductor, v_centro_ruta
      FROM collection_route WHERE id_route = p_id_ruta LIMIT 1;
    IF v_productor IS NULL OR v_conductor IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Finca o ruta inexistente';
    END IF;
    IF p_placa IS NULL OR NOT EXISTS (
        SELECT 1 FROM vehicle
         WHERE license_plate = p_placa
           AND capacity_liters >= p_litros
    ) THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'Vehiculo inexistente o con capacidad insuficiente';
    END IF;

    -- Dictamen sanitario
    IF p_acidez <= 18.0 AND UPPER(p_prueba_alcohol) = 'APROBADO' THEN
        SET v_dictamen = 'ACEPTADO';
        SET v_estado   = 'ACEPTADA';
        IF p_acidez BETWEEN 14.0 AND 17.0 AND p_grasa >= 3.5 AND p_proteina >= 3.2 THEN
            SET v_clasificacion = 'EXCELENTE_TIPO_A';
        ELSEIF p_acidez BETWEEN 14.0 AND 18.0 AND p_grasa >= 3.2 THEN
            SET v_clasificacion = 'ESTANDAR_TIPO_B';
        ELSE
            SET v_clasificacion = 'INDUSTRIAL_TIPO_C';
        END IF;
    ELSE
        SET v_dictamen      = 'RECHAZADO';
        SET v_estado        = 'RECHAZADA';
        SET v_clasificacion = 'RECHAZADA';
    END IF;

    START TRANSACTION;

    -- Bloquea la fila del tanque y valida que pertenezca al centro de la ruta
    SELECT collection_center_id_center, capacity_liters - current_content_liters
      INTO v_centro_tanque, v_disponible
      FROM storage_tanks
     WHERE id_tank = p_id_tanque
       AND collection_center_id_center = v_centro_ruta
       FOR UPDATE;

    IF v_centro_tanque IS NULL OR v_centro_tanque <> v_centro_ruta THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El tanque no existe o no pertenece al centro de la ruta';
    END IF;

    -- Cupo disponible (solo importa si la leche va a entrar al tanque)
    IF v_dictamen = 'ACEPTADO' AND v_disponible < p_litros THEN
        ROLLBACK;
        SET p_codigo_respuesta = -2;
        LEAVE main_block;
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
    );
    SET v_id_recepcion = LAST_INSERT_ID();

    INSERT INTO controles_calidad
        (id_recepcion, porcentaje_grasa, porcentaje_proteina, acidez_dornic, prueba_alcohol, resultado_dictamen)
    VALUES
        (v_id_recepcion, p_grasa, p_proteina, p_acidez, UPPER(p_prueba_alcohol), v_dictamen);

    IF v_dictamen = 'ACEPTADO' THEN
        UPDATE storage_tanks
           SET current_content_liters = current_content_liters + p_litros
         WHERE id_tank = p_id_tanque
           AND collection_center_id_center = v_centro_tanque;
        COMMIT;
        SET p_codigo_respuesta = 0;
    ELSE
        COMMIT;
        SET p_codigo_respuesta = -1;
    END IF;
END //
DELIMITER ;

-- ================================================================
-- PROCEDIMIENTOS ADICIONALES (version corregida de los originales)
-- ================================================================

-- Crear un pedido (estado en ingles, igual que el DEFAULT de customer_order)
DROP PROCEDURE IF EXISTS sp_crear_pedido;
DELIMITER //
CREATE PROCEDURE sp_crear_pedido(
    IN p_cliente INT,
    IN p_total   DECIMAL(14,2)
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM customer WHERE id_customer = p_cliente) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El cliente no existe';
    END IF;
    IF p_total IS NULL OR p_total <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El total debe ser mayor que cero';
    END IF;

    INSERT INTO customer_order (order_date, order_status, total, customer_id_customer)
    VALUES (NOW(), 'PENDING', p_total, p_cliente);

    SELECT LAST_INSERT_ID() AS id_pedido_creado;
END //
DELIMITER ;

-- Registrar un producto procesado (regla 6: debe pertenecer a un lote).
-- Regla 4: solo si el lote tiene al menos una entrega ACEPTADA asociada.
DROP PROCEDURE IF EXISTS sp_registrar_producto;
DELIMITER //
CREATE PROCEDURE sp_registrar_producto(
    IN p_nombre              VARCHAR(100),
    IN p_cantidad_producida  DECIMAL(10,2),
    IN p_cantidad_disponible DECIMAL(10,2),
    IN p_lote                INT
)
BEGIN
    DECLARE v_tanque INT DEFAULT NULL;
    DECLARE v_centro INT DEFAULT NULL;

    IF p_cantidad_producida <= 0 OR p_cantidad_disponible < 0
       OR p_cantidad_disponible > p_cantidad_producida THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Las cantidades del producto no son validas';
    END IF;

    SELECT storage_tanks_id_tank, storage_tanks_collection_center_id_center
      INTO v_tanque, v_centro
      FROM production_batches WHERE id_batch = p_lote LIMIT 1;
    IF v_tanque IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El lote indicado no existe';
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM lote_recepcion lr
          INNER JOIN milk_reception r ON r.id_reception = lr.id_recepcion
         WHERE lr.id_lote = p_lote AND r.estado_recepcion = 'ACEPTADA'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El lote no tiene entregas aceptadas asociadas';
    END IF;

    INSERT INTO processed_products (
        product_name, produced_quantity_KG, available_quantity_KG,
        production_batches_id_batch,
        production_batches_storage_tanks_id_tank,
        production_batches_storage_tanks_collection_center_id_center
    ) VALUES (
        p_nombre, p_cantidad_producida, p_cantidad_disponible,
        p_lote, v_tanque, v_centro
    );

    SELECT LAST_INSERT_ID() AS id_producto_creado;
END //
DELIMITER ;
