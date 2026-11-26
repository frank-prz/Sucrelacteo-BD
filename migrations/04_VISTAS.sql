-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 04 VISTAS
-- Equivale a 04_views.sql de MySQL.
-- Ejecutar DESPUES de 01_ESTRUCTURA, 02_DATOS y 03_CONSULTAS_DML.
--
-- Cambios respecto a MySQL:
--  * CURDATE()                 -> CURRENT_DATE
--  * CURDATE() + INTERVAL 1 DAY -> CURRENT_DATE + INTERVAL '1 day'
--  * LIKE 'Queso%' (MySQL no distingue mayúsculas) -> ILIKE
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- ----------------------------------------------------------------
-- VIEW-A. Monitoreo en tiempo real: recepciones de HOY sin dictamen
-- ----------------------------------------------------------------
CREATE OR REPLACE VIEW v_entregas_pendientes_laboratorio AS
SELECT
    r.id_reception           AS id_recepcion,
    r.reception_date         AS fecha_hora,
    f.farm_name              AS nombre_finca,
    f.municipality           AS municipio,
    r.vehicle_license_plate  AS placa_vehiculo,
    r.liters_delivered       AS litros_entregados
FROM milk_reception r
INNER JOIN farm f
        ON f.id_farm = r.farm_id_farm
       AND f.producer_id_producer = r.farm_producer_id_producer
WHERE r.reception_date >= CURRENT_DATE
  AND r.reception_date <  CURRENT_DATE + INTERVAL '1 day'
  AND NOT EXISTS (
        SELECT 1
        FROM controles_calidad cc
        WHERE cc.id_recepcion = r.id_reception
  );

-- ----------------------------------------------------------------
-- VIEW-B. Calidad consolidada de la leche cruda por ganadero
-- (solo recepciones que ya tienen control: INNER JOIN)
-- ----------------------------------------------------------------
CREATE OR REPLACE VIEW v_productores_calidad_consolidada AS
SELECT
    p.name                 AS nombre_productor,
    f.farm_name            AS nombre_finca,
    r.reception_date       AS fecha_recepcion,
    r.liters_delivered     AS litros,
    cc.acidez_dornic       AS acidez_dornic,
    cc.porcentaje_grasa    AS pct_grasa,
    cc.porcentaje_proteina AS pct_proteina,
    cc.resultado_dictamen  AS dictamen_final
FROM producer p
INNER JOIN farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN controles_calidad cc
        ON cc.id_recepcion = r.id_reception;

-- ----------------------------------------------------------------
-- VIEW-C. KPI de rendimiento lácteo por municipio
-- Municipio = ciudad del centro de acopio donde se recibe y transforma
-- la leche. Litros recibidos y kg de queso se calculan en subconsultas
-- independientes y luego se unen (así no se duplican filas).
--  * Litros rechazados: recepciones con estado_recepcion = 'RECHAZADA'.
--  * Kg de queso: productos de lotes cuyo product_type empieza por 'Queso'.
--  * evaluacion_zona: < 2 % EXCELENTE, 2 % a 5 % ALERTA, > 5 % CRITICA.
-- ----------------------------------------------------------------
CREATE OR REPLACE VIEW v_kpi_rendimiento_lacteo AS
SELECT
    k.municipio                 AS municipio,
    k.total_litros_acopiados    AS total_litros_acopiados,
    k.litros_rechazados         AS litros_rechazados,
    k.tasa_rechazo_pct          AS tasa_rechazo_pct,
    k.total_kg_queso            AS total_kg_queso,
    CASE
        WHEN k.tasa_rechazo_pct < 2  THEN 'ZONA_EXCELENTE'
        WHEN k.tasa_rechazo_pct <= 5 THEN 'ZONA_ALERTA'
        ELSE 'ZONA_CRITICA'
    END                         AS evaluacion_zona
FROM (
    SELECT
        m.municipio,
        m.total_litros_acopiados,
        m.litros_rechazados,
        ROUND(m.litros_rechazados / NULLIF(m.total_litros_acopiados, 0) * 100, 2) AS tasa_rechazo_pct,
        COALESCE(q.total_kg_queso, 0) AS total_kg_queso
    FROM (
        SELECT d.city AS municipio,
               SUM(r.liters_delivered) AS total_litros_acopiados,
               SUM(CASE WHEN r.estado_recepcion = 'RECHAZADA'
                        THEN r.liters_delivered ELSE 0 END) AS litros_rechazados
        FROM milk_reception r
        INNER JOIN storage_tanks t
                ON t.id_tank = r.storage_tanks_id_tank
               AND t.collection_center_id_center = r.storage_tanks_collection_center_id_center
        INNER JOIN collection_center ca ON ca.id_center = t.collection_center_id_center
        INNER JOIN address d            ON d.id_address = ca.address_id_address
        GROUP BY d.city
    ) m
    LEFT JOIN (
        SELECT d.city AS municipio,
               SUM(pp.produced_quantity_kg) AS total_kg_queso
        FROM processed_products pp
        INNER JOIN production_batches lp
                ON lp.id_batch = pp.production_batches_id_batch
        INNER JOIN storage_tanks t
                ON t.id_tank = lp.storage_tanks_id_tank
               AND t.collection_center_id_center = lp.storage_tanks_collection_center_id_center
        INNER JOIN collection_center ca ON ca.id_center = t.collection_center_id_center
        INNER JOIN address d            ON d.id_address = ca.address_id_address
        WHERE lp.product_type ILIKE 'Queso%'
        GROUP BY d.city
    ) q ON q.municipio = m.municipio
) k;

-- ================================================================
-- VISTAS ADICIONALES
-- ================================================================

-- Inventario de productos procesados por lote
CREATE OR REPLACE VIEW v_inventario_productos AS
SELECT
    pp.id_products,
    pp.product_name,
    pp.produced_quantity_kg,
    pp.available_quantity_kg,
    lp.id_batch,
    lp.product_type,
    lp.production_date,
    lp.batch_status
FROM processed_products pp
INNER JOIN production_batches lp
        ON pp.production_batches_id_batch = lp.id_batch
       AND pp.production_batches_storage_tanks_id_tank = lp.storage_tanks_id_tank
       AND pp.production_batches_storage_tanks_collection_center_id_center = lp.storage_tanks_collection_center_id_center;

-- Detalle de pedidos (LEFT JOIN a dispatches para no perder líneas si cambia el modelo)
CREATE OR REPLACE VIEW v_detalle_pedidos AS
SELECT
    p.id_order,
    p.order_date,
    p.order_status,
    c.id_customer,
    c.name AS nombre_cliente,
    pp.product_name,
    dp.requested_quantity,
    dp.unit_price,
    (dp.requested_quantity * dp.unit_price) AS subtotal,
    dp.dispatches_id_dispatches,
    d.destination AS destino_despacho
FROM customer_order p
INNER JOIN customer c ON p.customer_id_customer = c.id_customer
INNER JOIN order_detail dp
        ON p.id_order = dp.customer_order_id_order
       AND p.customer_id_customer = dp.customer_order_customer_id_customer
INNER JOIN processed_products pp
        ON dp.processed_products_id_products = pp.id_products
LEFT JOIN dispatches d ON d.id_dispatches = dp.dispatches_id_dispatches;

-- Resumen de recepción de leche (con estado y clasificación)
CREATE OR REPLACE VIEW v_recepcion_leche_resumen AS
SELECT
    r.id_reception,
    r.reception_date,
    f.farm_name,
    f.municipality,
    pr.name AS nombre_productor,
    r.liters_delivered,
    r.temperature,
    r.estado_recepcion,
    r.clasificacion_leche,
    t.id_tank,
    v.license_plate AS placa_vehiculo,
    rr.route_name   AS nombre_ruta
FROM milk_reception r
INNER JOIN farm f
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN producer pr ON f.producer_id_producer = pr.id_producer
INNER JOIN storage_tanks t
        ON r.storage_tanks_id_tank = t.id_tank
       AND r.storage_tanks_collection_center_id_center = t.collection_center_id_center
INNER JOIN vehicle v ON r.vehicle_license_plate = v.license_plate
INNER JOIN collection_route rr
        ON rr.id_route = r.collection_route_id_route
       AND rr.driver_id_driver = r.collection_route_driver_id_driver;

-- Consultar las vistas (en pgAdmin se ve solo la última; selecciona y ejecuta una a una)
SELECT * FROM v_entregas_pendientes_laboratorio;
SELECT * FROM v_productores_calidad_consolidada LIMIT 20;
SELECT * FROM v_kpi_rendimiento_lacteo;
SELECT * FROM v_inventario_productos;
SELECT * FROM v_detalle_pedidos;
SELECT * FROM v_recepcion_leche_resumen LIMIT 20;
