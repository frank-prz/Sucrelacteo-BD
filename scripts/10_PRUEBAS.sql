-- ================================================================
-- SUCRE_LACTEO - PRUEBAS Y DEMOSTRACIONES (opcional)  [VERSION ESQUEMA EN]
-- Ejecutar al final, cuando ya existan vistas, funciones, procedimientos
-- y triggers. Este script SI modifica datos (inserta recepciones,
-- controles, etc.).
-- Las lineas comentadas con "DEBE FALLAR" se ejecutan de a una: en
-- Workbench / consola, un error detiene el resto del script.
-- ================================================================
USE sucre_lacteo;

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
FROM storage_tanks;
SELECT fn_capacidad_disponible_tanque(999) AS tanque_inexistente;      -- 0.00

SELECT id_producer, name, fn_tasa_aceptacion_productor(id_producer) AS tasa_aceptacion_pct
FROM producer;

SELECT id_reception, fn_validar_aptitud_pasteurizacion(id_reception) AS aptitud
FROM milk_reception
WHERE id_reception IN (1, 2, 4, 25, 65, 999);   -- incluye pendiente (65) e inexistente (999)

-- ----------------------------------------------------------------
-- 3. PROCEDIMIENTOS + TRIGGERS A y B
-- ----------------------------------------------------------------
-- 3.1 Registrar llegada (queda PENDIENTE; el tanque aun no cambia)
--     OJO: ahora el procedimiento recibe la placa como 5to parametro.
SELECT id_tank, current_content_liters FROM storage_tanks WHERE id_tank IN (1,2);
CALL sp_registrar_recepcion_leche(1, 1, 500, 4.0, 'SLA101');
SET @rec_ok = (SELECT MAX(id_reception) FROM milk_reception);
SELECT id_reception, estado_recepcion, storage_tanks_id_tank, vehicle_license_plate
FROM milk_reception WHERE id_reception = @rec_ok;

-- 3.2 Laboratorio APRUEBA: estado ACEPTADA y trg_actualizar_contenido_tanque suma 500 L
CALL sp_registrar_control_calidad(@rec_ok, 3.60, 3.30, 15.5, 'APROBADO');
SELECT r.id_reception, r.estado_recepcion, r.clasificacion_leche, t.current_content_liters
FROM milk_reception r
JOIN storage_tanks t ON t.id_tank = r.storage_tanks_id_tank
WHERE r.id_reception = @rec_ok;

-- 3.3 Laboratorio RECHAZA por acidez: estado RECHAZADA y el tanque NO cambia
CALL sp_registrar_recepcion_leche(2, 2, 420, 4.2, 'SLA102');
SET @rec_mal = (SELECT MAX(id_reception) FROM milk_reception);
CALL sp_registrar_control_calidad(@rec_mal, 3.40, 3.10, 19.5, 'APROBADO');
SELECT id_reception, estado_recepcion, clasificacion_leche FROM milk_reception WHERE id_reception = @rec_mal;

-- 3.4 Validaciones del procedimiento de bascula (DEBEN FALLAR, de a una):
-- CALL sp_registrar_recepcion_leche(1, 1, 0, 4.0, 'SLA101');       -- litros <= 0
-- CALL sp_registrar_recepcion_leche(1, 1, 500, 20.0, 'SLA101');    -- temperatura fuera de 1.0-15.0
-- CALL sp_registrar_recepcion_leche(99, 1, 500, 4.0, 'SLA101');    -- finca inexistente
-- CALL sp_registrar_recepcion_leche(1, 1, 500, 4.0, 'XXX000');     -- vehiculo inexistente

-- 3.5 Procesamiento integral: un CALL por cada codigo de respuesta
CALL sp_procesar_acopio_integral(3, 3, 'SLA103', 5, 450, 4.1, 3.6, 3.3, 15.2, 'APROBADO', @cod);
SELECT @cod AS codigo_exito;                    --  0
CALL sp_procesar_acopio_integral(3, 3, 'SLA103', 5, 400, 4.1, 3.4, 3.1, 19.0, 'APROBADO', @cod);
SELECT @cod AS codigo_rechazo_sanitario;        -- -1
CALL sp_procesar_acopio_integral(1, 1, 'SLA101', 2, 9000, 4.0, 3.6, 3.3, 15.0, 'APROBADO', @cod);
SELECT @cod AS codigo_sin_capacidad;            -- -2 (tanque 2 no tiene 9.000 L libres)
CALL sp_procesar_acopio_integral(1, 1, 'SLA101', 1, 300, 30.0, 3.6, 3.3, 15.0, 'APROBADO', @cod);
SELECT @cod AS codigo_error_tecnico;            -- -3 (temperatura invalida)

-- 3.6 Procedimientos adicionales
CALL sp_crear_pedido(1, 150000);
CALL sp_registrar_producto('Queso costeno especial', 100, 100, 1);

-- ----------------------------------------------------------------
-- 4. TRIGGERS
-- ----------------------------------------------------------------
-- TRIGGER-B (DEBE FALLAR): desborde de tanque
-- UPDATE storage_tanks SET current_content_liters = 999999 WHERE id_tank = 1;

-- TRIGGER-C: auditoria de cambios en el analisis quimico
UPDATE controles_calidad SET acidez_dornic = 14.0, resultado_dictamen = 'ACEPTADO'
WHERE id_control = 5;
SELECT * FROM auditoria_controles_calidad ORDER BY id_auditoria DESC LIMIT 5;

-- Regla 4 (DEBE FALLAR): una entrega rechazada no avanza a transformacion
-- INSERT INTO lote_recepcion (id_lote, id_recepcion, litros_usados)
-- VALUES (1, (SELECT MIN(id_reception) FROM milk_reception WHERE estado_recepcion = 'RECHAZADA'), 100);

-- Regla 8 (DEBE FALLAR): distribuir mas de lo disponible
-- INSERT INTO product_dispatches (id_dispatches, id_products, quantity, unit_price)
-- VALUES (1, 2, 99999, 8000);

-- ----------------------------------------------------------------
-- 5. RETOS DDL
-- ----------------------------------------------------------------
-- CHECK de acidez (DEBE FALLAR): acidez fuera de 10.0 - 25.0
-- INSERT INTO controles_calidad (id_recepcion, porcentaje_grasa, porcentaje_proteina, acidez_dornic, prueba_alcohol, resultado_dictamen)
-- VALUES (1, 3.5, 3.2, 30.0, 'APROBADO', 'ACEPTADO');

-- ON DELETE RESTRICT (DEBE FALLAR): no se puede borrar una recepcion con control
-- DELETE FROM milk_reception WHERE id_reception = 1;

-- Uso del indice B-Tree compuesto (debe aparecer idx_controles_recepcion_dictamen)
EXPLAIN SELECT id_control FROM controles_calidad WHERE id_recepcion = 10 AND resultado_dictamen = 'RECHAZADO';

-- ----------------------------------------------------------------
-- 6. MODULO DE CAMPO (tablas agregadas al modelo)
-- ----------------------------------------------------------------
SELECT COUNT(*) AS vacas FROM mydb.Cows;
SELECT COUNT(*) AS veterinarios FROM mydb.Veterinarians;
-- FK compuesta Cows -> Farm (DEBE FALLAR): finca 1 NO pertenece al productor 2
-- INSERT INTO mydb.Cows (idCows,Breed,EarTag,Status,Weight,Name,Farm_id_farm,Farm_producer_id_producer,mastitis_details_id_mastitis,Supplement_history_id_history)
-- VALUES (99,'Holstein','SU-0099','Lactancia',500,'Prueba',1,2,1,1);
