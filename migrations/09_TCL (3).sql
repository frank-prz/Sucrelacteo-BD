-- ================================================================
-- SUCRELACTEO (PostgreSQL) - 09 TCL CORREGIDO
-- Equivale a 09_TCL (corregido).sql de MySQL: los tres retos TCL del PDF
-- Modelo de Negocio 5 (TCL-A, TCL-B y TCL-C).
-- Ejecutar DESPUES de los archivos 01 a 08 (el 06 ya con los cambios nuevos).
-- Este script SI modifica datos (inserta recepciones y mueve litros en los
-- tanques 1 y 2 del centro 1).
--
-- NOTA: las recepciones insertadas como ACEPTADA se suman manualmente al
-- tanque porque el trigger trg_actualizar_contenido_tanque se activa cuando
-- estado_recepcion CAMBIA mediante UPDATE a ACEPTADA, no cuando se inserta
-- directamente con ese estado.
--
-- *** MUY IMPORTANTE EN pgAdmin ***
-- * TCL-A (BEGIN ... COMMIT): selecciona SOLO ese bloque y presiona F5.
-- * El resto (CREATE PROCEDURE, CALL, SELECT): ejecútalo por partes
--   (selecciona y F5) para ver cada resultado. En los CALL el resultado
--   aparece en la pestaña "Data Output" (columna p_mensaje).
--
-- Cambios respecto a MySQL:
--  * START TRANSACTION -> BEGIN
--  * SET @x = LAST_INSERT_ID() -> currval() de la secuencia
--  * Dentro de un procedimiento de PostgreSQL no se usa START TRANSACTION /
--    COMMIT / ROLLBACK: el procedimiento ya es atómico y un bloque
--    BEGIN ... EXCEPTION funciona como SAVEPOINT + ROLLBACK TO SAVEPOINT.
--    El resultado es el mismo que en MySQL.
--  * Los CALL llevan NULL en el parámetro OUT y devuelven el mensaje como fila.
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- Quita las versiones anteriores de estos procedimientos (si existen)
DROP PROCEDURE IF EXISTS sp_tcl_acopio_con_validacion_calidad;
DROP PROCEDURE IF EXISTS sp_tcl_validar_calidad_y_recepcionar;
DROP PROCEDURE IF EXISTS sp_tcl_acopio_con_savepoint;

-- ----------------------------------------------------------------
-- TCL-A. Recepción + actualización del tanque en una sola transacción
-- Requisito: BEGIN, INSERT, UPDATE y COMMIT.
-- Se agrega también el control de calidad para mantener trazabilidad.
-- Los datos 1/1/SLA101/tanque 1 existen en el DML de prueba.
-- ----------------------------------------------------------------

SELECT id_tank, current_content_liters AS litros_antes
FROM storage_tanks
WHERE id_tank = 1 AND collection_center_id_center = 1;

-- >>> Ejecutar de BEGIN a COMMIT en un solo bloque (seleccionarlo y F5)
BEGIN;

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

-- El id de la recepción recién insertada (equivale a LAST_INSERT_ID())
INSERT INTO controles_calidad (
    id_recepcion,
    porcentaje_grasa,
    porcentaje_proteina,
    acidez_dornic,
    prueba_alcohol,
    resultado_dictamen
)
VALUES (
    currval(pg_get_serial_sequence('sucre_lacteo.milk_reception', 'id_reception')),
    3.60, 3.30, 15.0,
    'APROBADO',
    'ACEPTADO'
);

UPDATE storage_tanks
SET current_content_liters = current_content_liters + 600.00
WHERE id_tank = 1
  AND collection_center_id_center = 1;

COMMIT;
-- <<< fin del bloque

-- Verificar que la recepción y el control quedaron guardados
-- y que el tanque aumentó 600 litros.
SELECT r.id_reception, r.liters_delivered, r.estado_recepcion,
       c.resultado_dictamen
FROM milk_reception r
INNER JOIN controles_calidad c ON c.id_recepcion = r.id_reception
WHERE r.id_reception = currval(pg_get_serial_sequence('sucre_lacteo.milk_reception', 'id_reception'));

SELECT id_tank, current_content_liters AS litros_despues
FROM storage_tanks
WHERE id_tank = 1 AND collection_center_id_center = 1;


-- ----------------------------------------------------------------
-- TCL-B. ROLLBACK cuando la leche no cumple la calidad
-- Requisito: si acidez > 18 Dornic o alcohol RECHAZADO, cancelar la
-- recepción y no sumar litros al tanque.
--
-- La recepción se inserta como PENDIENTE dentro de la "transacción" (el bloque
-- BEGIN ... EXCEPTION). Si falla calidad se lanza el error 45001 y PostgreSQL
-- revierte todo lo hecho en el bloque (equivale al ROLLBACK). Si cumple, se
-- registra el control y el UPDATE activa el trigger que suma al tanque.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_tcl_validar_calidad_y_recepcionar(
    IN  p_id_finca        INT,
    IN  p_id_ruta         INT,
    IN  p_placa           VARCHAR(10),
    IN  p_id_tanque       INT,
    IN  p_litros          NUMERIC(10,2),
    IN  p_temperatura     NUMERIC(4,1),
    IN  p_grasa           NUMERIC(4,2),
    IN  p_proteina        NUMERIC(4,2),
    IN  p_acidez          NUMERIC(4,1),
    IN  p_prueba_alcohol  VARCHAR(10),
    OUT p_mensaje         VARCHAR(180)
)
LANGUAGE plpgsql
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_productor    INT := NULL;
    v_conductor    INT := NULL;
    v_centro_ruta  INT := NULL;
    v_disponible   NUMERIC(12,2) := NULL;
    v_id_recepcion INT := NULL;
BEGIN
    p_mensaje := NULL;

    BEGIN   -- "START TRANSACTION"
        -- Validación de datos de entrada
        IF p_litros IS NULL OR p_litros <= 0
           OR p_temperatura IS NULL OR p_temperatura < 1.0 OR p_temperatura > 15.0
           OR p_grasa IS NULL OR p_grasa <= 0
           OR p_proteina IS NULL OR p_proteina <= 0
           OR p_acidez IS NULL OR p_acidez < 10.0 OR p_acidez > 25.0
           OR p_prueba_alcohol IS NULL
           OR UPPER(p_prueba_alcohol) NOT IN ('APROBADO','RECHAZADO') THEN
            RAISE EXCEPTION 'Parametros de recepcion o laboratorio invalidos' USING ERRCODE = '45000';
        END IF;

        SELECT producer_id_producer
          INTO v_productor
          FROM farm
         WHERE id_farm = p_id_finca
         LIMIT 1;

        SELECT driver_id_driver, collection_center_id_center
          INTO v_conductor, v_centro_ruta
          FROM collection_route
         WHERE id_route = p_id_ruta
         LIMIT 1;

        IF v_productor IS NULL OR v_conductor IS NULL THEN
            RAISE EXCEPTION 'La finca o la ruta no existe' USING ERRCODE = '45000';
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM vehicle
             WHERE license_plate = p_placa
               AND capacity_liters >= p_litros
        ) THEN
            RAISE EXCEPTION 'El vehiculo no existe o no tiene capacidad suficiente' USING ERRCODE = '45000';
        END IF;

        -- Bloquea y verifica el tanque del mismo centro de la ruta.
        SELECT capacity_liters - current_content_liters
          INTO v_disponible
          FROM storage_tanks
         WHERE id_tank = p_id_tanque
           AND collection_center_id_center = v_centro_ruta
           FOR UPDATE;

        IF v_disponible IS NULL THEN
            RAISE EXCEPTION 'El tanque no existe o no pertenece al centro de la ruta' USING ERRCODE = '45000';
        END IF;

        -- Se registra primero como PENDIENTE dentro de la transacción.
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
        )
        RETURNING id_reception INTO v_id_recepcion;

        -- Condición sanitaria: se revierte todo y no se suma al tanque.
        IF p_acidez > 18.0 OR UPPER(p_prueba_alcohol) = 'RECHAZADO' THEN
            RAISE EXCEPTION 'rechazo sanitario' USING ERRCODE = '45001';   -- "ROLLBACK"
        END IF;

        IF v_disponible < p_litros THEN
            RAISE EXCEPTION 'Tanque sin capacidad suficiente' USING ERRCODE = '45000';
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

        -- "COMMIT": PostgreSQL confirma al terminar el CALL
        p_mensaje := format('ACEPTADA: recepcion %s guardada y litros agregados al tanque %s',
                            v_id_recepcion, p_id_tanque);
    EXCEPTION
        WHEN SQLSTATE '45001' THEN
            p_mensaje := format('RECHAZO SANITARIO: recepcion cancelada. Acidez: %s Dornic; prueba de alcohol: %s. No se modifico el tanque.',
                                p_acidez, UPPER(p_prueba_alcohol));
        WHEN OTHERS THEN
            p_mensaje := 'ERROR TECNICO: la transaccion fue revertida';
    END;
END;
$$;

-- Prueba 1: acidez superior a 18 -> ROLLBACK.
CALL sp_tcl_validar_calidad_y_recepcionar(
    1, 1, 'SLA101', 1, 400, 4.1, 3.6, 3.3, 19.5, 'APROBADO', NULL
);

-- Prueba 2: alcohol rechazado -> ROLLBACK.
CALL sp_tcl_validar_calidad_y_recepcionar(
    1, 1, 'SLA101', 1, 380, 4.1, 3.5, 3.2, 15.0, 'RECHAZADO', NULL
);

-- Comprobar que no quedaron recepciones nuevas por los dos rechazos.
SELECT id_reception, liters_delivered, estado_recepcion
FROM milk_reception
ORDER BY id_reception DESC
LIMIT 5;


-- ----------------------------------------------------------------
-- TCL-C. SAVEPOINT: conservar recepción y tanque, revertir solo lote
-- Requisito:
-- 1. Registrar recepción y actualizar tanque.
-- 2. SAVEPOINT sp_leche_recibida.
-- 3. Intentar crear lote con tanque inexistente (falla FK).
-- 4. ROLLBACK TO SAVEPOINT.
-- 5. COMMIT: conserva recepción y tanque, no conserva lote fallido.
-- (En PostgreSQL el bloque interno BEGIN ... EXCEPTION es el SAVEPOINT: si el
--  INSERT del lote falla, solo se revierte ese bloque.)
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_tcl_acopio_con_savepoint(
    IN  p_litros  NUMERIC(10,2),
    OUT p_mensaje VARCHAR(180)
)
LANGUAGE plpgsql
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_id_recepcion INT := NULL;
    v_fallo_lote   INT := 0;
BEGIN
    BEGIN   -- bloque externo: "START TRANSACTION"
        IF p_litros IS NULL OR p_litros <= 0 OR p_litros > 8000 THEN
            RAISE EXCEPTION 'Cantidad de litros invalida para el vehiculo SLA101' USING ERRCODE = '45000';
        END IF;

        -- Paso 1: registrar la recepción aceptada en el tanque 2 del centro 1.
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
        )
        RETURNING id_reception INTO v_id_recepcion;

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

        -- Paso 2 y 3: SAVEPOINT + simular falla de transformación. El tanque 999
        -- no existe, por lo que la FK de production_batches rechaza el INSERT.
        BEGIN
            INSERT INTO production_batches (
                production_date, product_type, yield, batch_status,
                storage_tanks_id_tank, storage_tanks_collection_center_id_center
            )
            VALUES (
                CURRENT_DATE, 'Leche descremada', 8.0, 'IN_PROCESS',
                999, 1
            );
        EXCEPTION
            WHEN OTHERS THEN
                -- Paso 4: ROLLBACK TO SAVEPOINT (solo se revierte el lote)
                v_fallo_lote := 1;
        END;

        IF v_fallo_lote = 1 THEN
            p_mensaje := format('Fallo de transformacion: se revirtio el lote. Se conserva la recepcion %s y el ingreso de %s litros al tanque 2.',
                                v_id_recepcion, p_litros);
        ELSE
            p_mensaje := format('Lote registrado correctamente para la recepcion %s.', v_id_recepcion);
        END IF;
        -- Paso 5: el COMMIT lo hace PostgreSQL al terminar el CALL
    EXCEPTION
        WHEN OTHERS THEN
            p_mensaje := 'ERROR TECNICO antes del SAVEPOINT: transaccion revertida';
    END;
END;
$$;

-- Estado anterior del tanque 2 y cantidad de lotes.
SELECT id_tank, current_content_liters AS litros_antes
FROM storage_tanks
WHERE id_tank = 2 AND collection_center_id_center = 1;

SELECT COUNT(*) AS lotes_antes FROM production_batches;

-- Ejecutar el escenario de falla controlada.
CALL sp_tcl_acopio_con_savepoint(700, NULL);

-- Verificar: la recepción queda guardada, el tanque aumenta 700 L
-- y el lote con tanque 999 no se crea.
SELECT id_tank, current_content_liters AS litros_despues
FROM storage_tanks
WHERE id_tank = 2 AND collection_center_id_center = 1;

SELECT COUNT(*) AS lotes_despues FROM production_batches;

SELECT id_reception, liters_delivered, estado_recepcion
FROM milk_reception
ORDER BY id_reception DESC
LIMIT 3;
