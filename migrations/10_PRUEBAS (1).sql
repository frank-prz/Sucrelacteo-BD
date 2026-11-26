-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 10 PRUEBAS Y DEMOSTRACIONES (opcional)
-- Equivale a 10_PRUEBAS.sql de MySQL.
-- Ejecutar al final, cuando ya existan vistas, funciones, procedimientos
-- y triggers. Este script SI modifica datos (inserta recepciones, controles...).
--
-- Cómo leer los resultados en pgAdmin:
--  * Los SELECT muestran su tabla de resultados (si ejecutas todo el archivo,
--    solo se ve la del último; para ver cada una, selecciónala y presiona F5).
--  * Los bloques DO $$ ... $$ imprimen su resultado con RAISE NOTICE: míralo en
--    la pestaña "Messages" (Mensajes) de pgAdmin.
--  * Las líneas comentadas con "DEBE FALLAR" se ejecutan de a una: un error
--    detiene el resto del script.
--
-- Cambios respecto a MySQL:
--  * Las variables de sesión @rec_ok / @cod no existen: PostgreSQL no permite
--    una subconsulta como argumento de CALL, así que esos pasos van en bloques
--    DO con variables locales.
--  * Los CALL llevan NULL en los parámetros OUT.
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- ----------------------------------------------------------------
-- 1. VISTAS
-- ----------------------------------------------------------------
SELECT * FROM v_entregas_pendientes_laboratorio;          -- recepciones de HOY sin control
SELECT * FROM v_productores_calidad_consolidada LIMIT 10;
SELECT * FROM v_kpi_rendimiento_lacteo;                   -- debe mostrar zonas EXCELENTE, ALERTA y CRITICA

-- ----------------------------------------------------------------
-- 2. FUNCIONES
-- ----------------------------------------------------------------
SELECT id_tank, capacity_liters, current_content_liters,
       fn_capacidad_disponible_tanque(id_tank) AS disponible
FROM storage_tanks ORDER BY id_tank;
SELECT fn_capacidad_disponible_tanque(999) AS tanque_inexistente;      -- 0.00

SELECT id_producer, name, fn_tasa_aceptacion_productor(id_producer) AS tasa_aceptacion_pct
FROM producer ORDER BY id_producer;

-- Incluye pendiente (65) e inexistente (999); ids tomados de una lista, no de la tabla
SELECT i AS id_reception, fn_validar_aptitud_pasteurizacion(i) AS aptitud
FROM (VALUES (1),(2),(4),(25),(65),(999)) AS t(i);

-- ----------------------------------------------------------------
-- 3. PROCEDIMIENTOS + TRIGGERS A y B
-- ----------------------------------------------------------------
-- 3.1 Registrar llegada (queda PENDIENTE; el tanque aún no cambia)
--     El procedimiento recibe la placa como 5.º parámetro.
SELECT id_tank, current_content_liters FROM storage_tanks WHERE id_tank IN (1,2) ORDER BY id_tank;
CALL sp_registrar_recepcion_leche(1, 1, 500, 4.0, 'SLA101', NULL, NULL, NULL);

-- 3.2 y 3.3 Laboratorio APRUEBA una recepción y RECHAZA otra (todo en un bloque).
--   Aprobada: estado ACEPTADA y trg_actualizar_contenido_tanque suma 500 L.
--   Rechazada por acidez: estado RECHAZADA y el tanque NO cambia.
DO $$
DECLARE
    v_ok  INT;  v_mal INT;
    v_t   INT;  v_v   VARCHAR;
    v_d   VARCHAR; v_e VARCHAR; v_c VARCHAR;
BEGIN
    -- la recepción PENDIENTE creada en 3.1 (la más reciente)
    SELECT MAX(id_reception) INTO v_ok FROM milk_reception;
    CALL sp_registrar_control_calidad(v_ok, 3.60, 3.30, 15.5, 'APROBADO', v_d, v_e, v_c);
    RAISE NOTICE '3.2 recepcion % -> dictamen %, estado %, clasificacion %', v_ok, v_d, v_e, v_c;

    CALL sp_registrar_recepcion_leche(2, 2, 420, 4.2, 'SLA102', v_mal, v_t, v_v);
    CALL sp_registrar_control_calidad(v_mal, 3.40, 3.10, 19.5, 'APROBADO', v_d, v_e, v_c);
    RAISE NOTICE '3.3 recepcion % -> dictamen %, estado %, clasificacion %', v_mal, v_d, v_e, v_c;
END $$;

SELECT r.id_reception, r.estado_recepcion, r.clasificacion_leche, r.liters_delivered,
       t.id_tank, t.current_content_liters
FROM milk_reception r
JOIN storage_tanks t ON t.id_tank = r.storage_tanks_id_tank
ORDER BY r.id_reception DESC LIMIT 2;

-- 3.4 Validaciones del procedimiento de báscula (DEBEN FALLAR, de a una):
-- CALL sp_registrar_recepcion_leche(1, 1, 0, 4.0, 'SLA101', NULL, NULL, NULL);       -- litros <= 0
-- CALL sp_registrar_recepcion_leche(1, 1, 500, 20.0, 'SLA101', NULL, NULL, NULL);    -- temperatura fuera de 1.0-15.0
-- CALL sp_registrar_recepcion_leche(99, 1, 500, 4.0, 'SLA101', NULL, NULL, NULL);    -- finca inexistente
-- CALL sp_registrar_recepcion_leche(1, 1, 500, 4.0, 'XXX000', NULL, NULL, NULL);     -- vehículo inexistente

-- 3.5 Procesamiento integral: un CALL por cada código de respuesta
DO $$
DECLARE
    v_cod INT;
BEGIN
    CALL sp_procesar_acopio_integral(3, 3, 'SLA103', 5, 450, 4.1, 3.6, 3.3, 15.2, 'APROBADO', v_cod);
    RAISE NOTICE 'codigo_exito              = %  (esperado  0)', v_cod;
    CALL sp_procesar_acopio_integral(3, 3, 'SLA103', 5, 400, 4.1, 3.4, 3.1, 19.0, 'APROBADO', v_cod);
    RAISE NOTICE 'codigo_rechazo_sanitario  = %  (esperado -1)', v_cod;
    CALL sp_procesar_acopio_integral(1, 1, 'SLA101', 2, 90000, 4.0, 3.6, 3.3, 15.0, 'APROBADO', v_cod);
    RAISE NOTICE 'codigo_sin_capacidad      = %  (esperado -2)', v_cod;
    CALL sp_procesar_acopio_integral(1, 1, 'SLA101', 1, 300, 30.0, 3.6, 3.3, 15.0, 'APROBADO', v_cod);
    RAISE NOTICE 'codigo_error_tecnico      = %  (esperado -3)', v_cod;
END $$;

-- 3.6 Procedimientos adicionales
CALL sp_crear_pedido(1, 150000, NULL);
CALL sp_registrar_producto('Queso costeno especial', 100, 100, 1, NULL);

-- ----------------------------------------------------------------
-- 4. TRIGGERS
-- ----------------------------------------------------------------
-- TRIGGER-B (DEBE FALLAR): desborde de tanque
-- UPDATE storage_tanks SET current_content_liters = 999999 WHERE id_tank = 1;

-- TRIGGER-C: auditoría de cambios en el análisis químico
UPDATE controles_calidad SET acidez_dornic = 14.0, resultado_dictamen = 'ACEPTADO'
WHERE id_control = 5;
SELECT * FROM auditoria_controles_calidad ORDER BY id_auditoria DESC LIMIT 5;

-- Regla 4 (DEBE FALLAR): una entrega rechazada no avanza a transformación
-- INSERT INTO lote_recepcion (id_lote, id_recepcion, litros_usados)
-- VALUES (1, (SELECT MIN(id_reception) FROM milk_reception WHERE estado_recepcion = 'RECHAZADA'), 100);

-- Regla 8 (DEBE FALLAR): distribuir más de lo disponible
-- INSERT INTO product_dispatches (id_dispatches, id_products, quantity, unit_price)
-- VALUES (1, 2, 99999, 8000);

-- ----------------------------------------------------------------
-- 5. RETOS DDL
-- ----------------------------------------------------------------
-- CHECK de acidez (DEBE FALLAR): acidez fuera de 10.0 - 25.0
-- INSERT INTO controles_calidad (id_recepcion, porcentaje_grasa, porcentaje_proteina, acidez_dornic, prueba_alcohol, resultado_dictamen)
-- VALUES (1, 3.5, 3.2, 30.0, 'APROBADO', 'ACEPTADO');

-- ON DELETE RESTRICT (DEBE FALLAR): no se puede borrar una recepción con control
-- DELETE FROM milk_reception WHERE id_reception = 1;

-- Uso del índice B-Tree compuesto. La tabla es pequeña y PostgreSQL prefiere
-- recorrerla completa; para forzar el índice y verlo en el plan se desactiva
-- temporalmente el recorrido secuencial. Ejecutar las 3 líneas juntas.
SET enable_seqscan = off;
EXPLAIN SELECT id_control FROM controles_calidad WHERE id_recepcion = 10 AND resultado_dictamen = 'RECHAZADO';
RESET enable_seqscan;

-- ----------------------------------------------------------------
-- 6. MÓDULO DE CAMPO (tablas agregadas al modelo)
-- ----------------------------------------------------------------
SELECT COUNT(*) AS vacas FROM mydb.cows;
SELECT COUNT(*) AS veterinarios FROM mydb.veterinarians;
-- FK compuesta cows -> farm (DEBE FALLAR): finca 1 NO pertenece al productor 2
-- INSERT INTO mydb.cows (idcows,breed,eartag,status,weight,name,farm_id_farm,farm_producer_id_producer,mastitis_details_id_mastitis,supplement_history_id_history)
-- VALUES (99,'Holstein','SU-0099','Lactancia',500,'Prueba',1,2,1,1);
