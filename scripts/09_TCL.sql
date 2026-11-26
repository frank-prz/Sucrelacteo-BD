-- ================================================================
-- SUCRELACTEO - TCL CORREGIDO (MySQL 8.0+)
-- Basado en los tres retos TCL del PDF Modelo de Negocio 5.
-- Ejecutar despues de:
-- 01_SUCRELACTEO_EN.sql
-- 02_DDL_RETOS_CORREGIDO.sql
-- 03_DML.sql
-- 07_triggers.sql
--
-- Este archivo utiliza los nombres reales del modelo:
-- milk_reception, controles_calidad, storage_tanks,
-- production_batches, Farm, collection_route y vehicle.
--
-- NOTA: las recepciones insertadas como ACEPTADA se suman manualmente
-- al tanque porque el trigger trg_actualizar_contenido_tanque se activa
-- cuando estado_recepcion CAMBIA mediante UPDATE a ACEPTADA, no cuando
-- se inserta directamente con ese estado.
-- ================================================================

USE sucre_lacteo;

-- ----------------------------------------------------------------
-- TCL-A. Recepcion + actualizacion del tanque en una sola transaccion
-- Requisito: BEGIN/START TRANSACTION, INSERT, UPDATE y COMMIT.
-- Se agrega tambien el control de calidad para mantener trazabilidad.
-- Los datos 1/1/SLA101/tanque 1 existen en el DML de prueba.
-- ----------------------------------------------------------------

SELECT id_tank, current_content_liters AS litros_antes
FROM storage_tanks
WHERE id_tank = 1 AND collection_center_id_center = 1;

START TRANSACTION;

INSERT INTO milk_reception (
    reception_date,
    liters_delivered,
    temperature,
    farm_id_farm,
    farm_producer_id_producer,
    collection_route_id_route,
    collection_route_driver_id_driver,
    vehicle_license_plate,
    storage_tanks_id_tank,
    storage_tanks_collection_center_id_center,
    estado_recepcion,
    clasificacion_leche
)
VALUES (
    NOW(), 600.00, 4.2,
    1, 1,
    1, 1,
    'SLA101',
    1, 1,
    'ACEPTADA',
    'ESTANDAR_TIPO_B'
);

SET @id_recepcion_tcl_a = LAST_INSERT_ID();

INSERT INTO controles_calidad (
    id_recepcion,
    porcentaje_grasa,
    porcentaje_proteina,
    acidez_dornic,
    prueba_alcohol,
    resultado_dictamen
)
VALUES (
    @id_recepcion_tcl_a,
    3.60, 3.30, 15.0,
    'APROBADO',
    'ACEPTADO'
);

UPDATE storage_tanks
SET current_content_liters = current_content_liters + 600.00
WHERE id_tank = 1
  AND collection_center_id_center = 1;

COMMIT;

-- Verificar que la recepcion y el control quedaron guardados
-- y que el tanque aumento 600 litros.
SELECT r.id_reception, r.liters_delivered, r.estado_recepcion,
       c.resultado_dictamen
FROM milk_reception r
INNER JOIN controles_calidad c ON c.id_recepcion = r.id_reception
WHERE r.id_reception = @id_recepcion_tcl_a;

SELECT id_tank, current_content_liters AS litros_despues
FROM storage_tanks
WHERE id_tank = 1 AND collection_center_id_center = 1;


-- ----------------------------------------------------------------
-- TCL-B. ROLLBACK cuando la leche no cumple la calidad
-- Requisito: si acidez > 18 Dornic o alcohol RECHAZADO,
-- cancelar la recepcion y no sumar litros al tanque.
--
-- La recepcion se inserta como PENDIENTE dentro de la transaccion.
-- Si falla calidad, ROLLBACK elimina la recepcion. Si cumple, se
-- registra el control y el UPDATE activa el trigger que suma al tanque.
-- ----------------------------------------------------------------

DROP PROCEDURE IF EXISTS sp_tcl_validar_calidad_y_recepcionar;
DELIMITER //

CREATE PROCEDURE sp_tcl_validar_calidad_y_recepcionar(
    IN  p_id_finca        INT,
    IN  p_id_ruta         INT,
    IN  p_placa           VARCHAR(10),
    IN  p_id_tanque       INT,
    IN  p_litros          DECIMAL(10,2),
    IN  p_temperatura     DECIMAL(4,1),
    IN  p_grasa           DECIMAL(4,2),
    IN  p_proteina        DECIMAL(4,2),
    IN  p_acidez          DECIMAL(4,1),
    IN  p_prueba_alcohol  VARCHAR(10),
    OUT p_mensaje         VARCHAR(180)
)
proc: BEGIN
    DECLARE v_productor INT DEFAULT NULL;
    DECLARE v_conductor INT DEFAULT NULL;
    DECLARE v_centro_ruta INT DEFAULT NULL;
    DECLARE v_disponible DECIMAL(12,2) DEFAULT NULL;
    DECLARE v_id_recepcion INT DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_mensaje = 'ERROR TECNICO: la transaccion fue revertida';
    END;

    SET p_mensaje = NULL;

    -- Validacion de datos de entrada
    IF p_litros IS NULL OR p_litros <= 0
       OR p_temperatura IS NULL OR p_temperatura < 1.0 OR p_temperatura > 15.0
       OR p_grasa IS NULL OR p_grasa <= 0
       OR p_proteina IS NULL OR p_proteina <= 0
       OR p_acidez IS NULL OR p_acidez < 10.0 OR p_acidez > 25.0
       OR p_prueba_alcohol IS NULL
       OR UPPER(p_prueba_alcohol) NOT IN ('APROBADO','RECHAZADO') THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'Parametros de recepcion o laboratorio invalidos';
    END IF;

    SELECT producer_id_producer
      INTO v_productor
      FROM Farm
     WHERE id_farm = p_id_finca
     LIMIT 1;

    SELECT driver_id_driver, collection_center_id_center
      INTO v_conductor, v_centro_ruta
      FROM collection_route
     WHERE id_route = p_id_ruta
     LIMIT 1;

    IF v_productor IS NULL OR v_conductor IS NULL THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'La finca o la ruta no existe';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM vehicle
         WHERE license_plate = p_placa
           AND capacity_liters >= p_litros
    ) THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'El vehiculo no existe o no tiene capacidad suficiente';
    END IF;

    START TRANSACTION;

    -- Bloquea y verifica el tanque del mismo centro de la ruta.
    SELECT capacity_liters - current_content_liters
      INTO v_disponible
      FROM storage_tanks
     WHERE id_tank = p_id_tanque
       AND collection_center_id_center = v_centro_ruta
     FOR UPDATE;

    IF v_disponible IS NULL THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'El tanque no existe o no pertenece al centro de la ruta';
    END IF;

    -- Se registra primero como PENDIENTE dentro de la transaccion.
    INSERT INTO milk_reception (
        reception_date, liters_delivered, temperature,
        farm_id_farm, farm_producer_id_producer,
        collection_route_id_route, collection_route_driver_id_driver,
        vehicle_license_plate,
        storage_tanks_id_tank, storage_tanks_collection_center_id_center,
        estado_recepcion
    )
    VALUES (
        NOW(), p_litros, p_temperatura,
        p_id_finca, v_productor,
        p_id_ruta, v_conductor,
        p_placa,
        p_id_tanque, v_centro_ruta,
        'PENDIENTE'
    );

    SET v_id_recepcion = LAST_INSERT_ID();

    -- Condicion sanitaria: se revierte todo y no se suma al tanque.
    IF p_acidez > 18.0 OR UPPER(p_prueba_alcohol) = 'RECHAZADO' THEN
        ROLLBACK;
        SET p_mensaje = CONCAT(
            'RECHAZO SANITARIO: recepcion cancelada. Acidez: ',
            p_acidez, ' Dornic; prueba de alcohol: ',
            UPPER(p_prueba_alcohol),
            '. No se modifico el tanque.'
        );
        LEAVE proc;
    END IF;

    IF v_disponible < p_litros THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'Tanque sin capacidad suficiente';
    END IF;

    INSERT INTO controles_calidad (
        id_recepcion, porcentaje_grasa, porcentaje_proteina,
        acidez_dornic, prueba_alcohol, resultado_dictamen
    )
    VALUES (
        v_id_recepcion, p_grasa, p_proteina,
        p_acidez, UPPER(p_prueba_alcohol), 'ACEPTADO'
    );

    -- Este cambio activa trg_actualizar_contenido_tanque.
    UPDATE milk_reception
       SET estado_recepcion = 'ACEPTADA',
           clasificacion_leche = CASE
               WHEN p_acidez BETWEEN 14.0 AND 17.0
                    AND p_grasa >= 3.5 AND p_proteina >= 3.2
                   THEN 'EXCELENTE_TIPO_A'
               WHEN p_acidez BETWEEN 14.0 AND 18.0 AND p_grasa >= 3.2
                   THEN 'ESTANDAR_TIPO_B'
               ELSE 'INDUSTRIAL_TIPO_C'
           END
     WHERE id_reception = v_id_recepcion;

    COMMIT;
    SET p_mensaje = CONCAT(
        'ACEPTADA: recepcion ', v_id_recepcion,
        ' guardada y litros agregados al tanque ', p_id_tanque
    );
END //

DELIMITER ;

-- Prueba 1: acidez superior a 18 -> ROLLBACK.
CALL sp_tcl_validar_calidad_y_recepcionar(
    1, 1, 'SLA101', 1, 400, 4.1, 3.6, 3.3, 19.5, 'APROBADO', @mensaje_tcl_b1
);
SELECT @mensaje_tcl_b1 AS resultado_acidez;

-- Prueba 2: alcohol rechazado -> ROLLBACK.
CALL sp_tcl_validar_calidad_y_recepcionar(
    1, 1, 'SLA101', 1, 380, 4.1, 3.5, 3.2, 15.0, 'RECHAZADO', @mensaje_tcl_b2
);
SELECT @mensaje_tcl_b2 AS resultado_alcohol;

-- Comprobar que no quedaron recepciones nuevas por los dos rechazos.
SELECT id_reception, liters_delivered, estado_recepcion
FROM milk_reception
ORDER BY id_reception DESC
LIMIT 5;


-- ----------------------------------------------------------------
-- TCL-C. SAVEPOINT: conservar recepcion y tanque, revertir solo lote
-- Requisito:
-- 1. Registrar recepcion y actualizar tanque.
-- 2. SAVEPOINT sp_leche_recibida.
-- 3. Intentar crear lote con tanque inexistente (falla FK).
-- 4. ROLLBACK TO SAVEPOINT.
-- 5. COMMIT: conserva recepcion y tanque, no conserva lote fallido.
-- ----------------------------------------------------------------

DROP PROCEDURE IF EXISTS sp_tcl_acopio_con_savepoint;
DELIMITER //

CREATE PROCEDURE sp_tcl_acopio_con_savepoint(
    IN  p_litros  DECIMAL(10,2),
    OUT p_mensaje VARCHAR(180)
)
BEGIN
    DECLARE v_id_recepcion INT DEFAULT NULL;
    DECLARE v_fallo_lote INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_mensaje = 'ERROR TECNICO antes del SAVEPOINT: transaccion revertida';
    END;

    IF p_litros IS NULL OR p_litros <= 0 OR p_litros > 8000 THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'Cantidad de litros invalida para el vehiculo SLA101';
    END IF;

    START TRANSACTION;

    -- Paso 1: registrar la recepcion aceptada en el tanque 2 del centro 1.
    INSERT INTO milk_reception (
        reception_date, liters_delivered, temperature,
        farm_id_farm, farm_producer_id_producer,
        collection_route_id_route, collection_route_driver_id_driver,
        vehicle_license_plate,
        storage_tanks_id_tank, storage_tanks_collection_center_id_center,
        estado_recepcion, clasificacion_leche
    )
    VALUES (
        NOW(), p_litros, 4.0,
        11, 1,
        1, 1,
        'SLA101',
        2, 1,
        'ACEPTADA', 'ESTANDAR_TIPO_B'
    );

    SET v_id_recepcion = LAST_INSERT_ID();

    INSERT INTO controles_calidad (
        id_recepcion, porcentaje_grasa, porcentaje_proteina,
        acidez_dornic, prueba_alcohol, resultado_dictamen
    )
    VALUES (v_id_recepcion, 3.6, 3.3, 15.0, 'APROBADO', 'ACEPTADO');

    -- Como se insertó directamente en estado ACEPTADA, se suma manualmente.
    UPDATE storage_tanks
       SET current_content_liters = current_content_liters + p_litros
     WHERE id_tank = 2
       AND collection_center_id_center = 1;

    -- Paso 2: punto de restauracion despues de guardar la recepcion.
    SAVEPOINT sp_leche_recibida;

    -- Paso 3: simular falla de transformacion. El tanque 999 no existe,
    -- por lo que la FK de production_batches debe rechazar el INSERT.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
            SET v_fallo_lote = 1;

        INSERT INTO production_batches (
            production_date, product_type, `yield`, batch_status,
            storage_tanks_id_tank, storage_tanks_collection_center_id_center
        )
        VALUES (
            CURDATE(), 'Leche descremada', 8.0, 'IN_PROCESS',
            999, 1
        );
    END;

    -- Paso 4: si fallo el lote, se revierte solo lo posterior al SAVEPOINT.
    IF v_fallo_lote = 1 THEN
        ROLLBACK TO SAVEPOINT sp_leche_recibida;
        SET p_mensaje = CONCAT(
            'Fallo de transformacion: se revirtio el lote. ',
            'Se conserva la recepcion ', v_id_recepcion,
            ' y el ingreso de ', p_litros, ' litros al tanque 2.'
        );
    ELSE
        SET p_mensaje = CONCAT(
            'Lote registrado correctamente para la recepcion ',
            v_id_recepcion, '.'
        );
    END IF;

    -- Paso 5: confirma la recepcion y el saldo del tanque.
    COMMIT;
END //

DELIMITER ;

-- Estado anterior del tanque 2 y cantidad de lotes.
SELECT id_tank, current_content_liters AS litros_antes
FROM storage_tanks
WHERE id_tank = 2 AND collection_center_id_center = 1;

SELECT COUNT(*) AS lotes_antes FROM production_batches;

-- Ejecutar el escenario de falla controlada.
CALL sp_tcl_acopio_con_savepoint(700, @mensaje_tcl_c);
SELECT @mensaje_tcl_c AS resultado_savepoint;

-- Verificar: la recepcion queda guardada, el tanque aumenta 700 L
-- y el lote con tanque 999 no se crea.
SELECT id_tank, current_content_liters AS litros_despues
FROM storage_tanks
WHERE id_tank = 2 AND collection_center_id_center = 1;

SELECT COUNT(*) AS lotes_despues FROM production_batches;

SELECT id_reception, liters_delivered, estado_recepcion
FROM milk_reception
ORDER BY id_reception DESC
LIMIT 3;
