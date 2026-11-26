-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 03 DML: UPDATE, DELETE y CONSULTAS
-- Equivale a las secciones 2 a 7 de 03_DML.sql de MySQL.
-- Ejecutar DESPUES de 02_DATOS.sql y ANTES de vistas/funciones/triggers
-- (así los UPDATE no disparan triggers).
--
-- Cambios de sintaxis respecto a MySQL:
--  * YEAR(x) / MONTH(x)  -> EXTRACT(YEAR FROM x) / EXTRACT(MONTH FROM x)
--  * LIKE (en MySQL no distingue mayúsculas) -> ILIKE para conservar ese comportamiento
--  * START TRANSACTION -> BEGIN (la demostración con ROLLBACK está en 09_TCL.sql)
-- NOTA: pgAdmin muestra solo el resultado de la ÚLTIMA consulta cuando ejecutas
-- todo el archivo. Para ver cada resultado, selecciona la consulta y presiona F5.
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- ------------------------------------------------
-- 2. UPDATE
-- ------------------------------------------------
UPDATE processed_products
SET available_quantity_kg = available_quantity_kg - 5
WHERE id_products = 1 AND available_quantity_kg >= 5;

UPDATE customer_order SET order_status = 'IN_PREPARATION'
WHERE id_order IN (2,5,8) AND order_status = 'PENDING';

-- No altera liquidaciones ya calculadas: settlement_details guarda applied_price
UPDATE milk_price SET price_per_liter = price_per_liter + 100
WHERE classification = 'EXCELENTE_TIPO_A';

UPDATE storage_tanks SET current_content_liters = current_content_liters + 100
WHERE id_tank = 1 AND collection_center_id_center = 1
  AND current_content_liters + 100 <= capacity_liters;

-- ------------------------------------------------
-- 3. DELETE (solo registros hijos de demostración; nunca recepciones)
-- Paddock y Field_Report no tienen tablas hijas, por eso se pueden borrar.
-- ------------------------------------------------
DELETE FROM paddock WHERE id_paddock = 10 AND farm_id_farm = 10;

-- (El DELETE de field_report con ROLLBACK se demuestra en 09_TCL.sql)

-- ================================================================
-- 4. DML - JOIN (retos del PDF)
-- ================================================================

-- JOIN-A. Litros entregados por ganadero con finca y ruta de recolección
SELECT
    p.name               AS nombre_productor,
    f.farm_name          AS nombre_finca,
    f.municipality       AS municipio,
    rr.route_name        AS nombre_ruta,
    r.reception_date     AS fecha_recepcion,
    r.liters_delivered   AS litros_entregados
FROM producer p
INNER JOIN farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN collection_route rr
        ON rr.id_route = r.collection_route_id_route
       AND rr.driver_id_driver = r.collection_route_driver_id_driver
ORDER BY r.reception_date, p.name;

-- JOIN-B. Facturación mensual por ganadero en las rutas San Jorge y Sabana
-- Solo se factura leche ACEPTADA (la rechazada o pendiente no se paga).
-- Si el docente pide incluir todo, basta quitar la línea del estado.
SELECT
    EXTRACT(YEAR  FROM r.reception_date)::INT   AS anio,
    EXTRACT(MONTH FROM r.reception_date)::INT   AS mes,
    p.name                                      AS nombre_productor,
    SUM(r.liters_delivered)                     AS total_litros,
    ROUND(AVG(r.liters_delivered), 2)           AS promedio_litros_por_entrega,
    COUNT(*)                                    AS numero_entregas
FROM producer p
INNER JOIN farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN collection_route rr
        ON rr.id_route = r.collection_route_id_route
       AND rr.driver_id_driver = r.collection_route_driver_id_driver
WHERE (rr.route_name ILIKE '%San Jorge%' OR rr.route_name ILIKE '%Sabana%')
  AND r.estado_recepcion = 'ACEPTADA'
GROUP BY 1, 2, p.id_producer, p.name
ORDER BY total_litros DESC;

-- JOIN-C. Auditoría INVIMA: finca -> calidad -> tanque -> lote -> despacho -> cliente
-- El lote se conecta con la entrega por lote_recepcion (regla 5), de modo que
-- solo aparecen las entregas que realmente alimentaron ese lote.
SELECT
    p.name                   AS nombre_productor,
    f.farm_name              AS nombre_finca,
    r.id_reception           AS id_recepcion,
    r.liters_delivered       AS litros_entregados,
    cc.acidez_dornic         AS acidez_dornic,
    t.id_tank                AS tanque_almacenamiento,
    lp.id_batch              AS id_lote,
    lp.product_type          AS tipo_producto_derivado,
    lp.yield                 AS rendimiento_kg,
    d.dispatch_date          AS fecha_despacho,
    cl.name                  AS cliente_destino
FROM producer p
INNER JOIN farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN controles_calidad cc
        ON cc.id_recepcion = r.id_reception
INNER JOIN storage_tanks t
        ON t.id_tank = r.storage_tanks_id_tank
       AND t.collection_center_id_center = r.storage_tanks_collection_center_id_center
INNER JOIN lote_recepcion lr
        ON lr.id_recepcion = r.id_reception
INNER JOIN production_batches lp
        ON lp.id_batch = lr.id_lote
INNER JOIN processed_products pp
        ON pp.production_batches_id_batch = lp.id_batch
INNER JOIN product_dispatches dpr
        ON dpr.id_products = pp.id_products
INNER JOIN dispatches d
        ON d.id_dispatches = dpr.id_dispatches
INNER JOIN order_detail dp
        ON dp.dispatches_id_dispatches = d.id_dispatches
       AND dp.processed_products_id_products = pp.id_products
INNER JOIN customer_order pe
        ON pe.id_order = dp.customer_order_id_order
       AND pe.customer_id_customer = dp.customer_order_customer_id_customer
INNER JOIN customer cl
        ON cl.id_customer = pe.customer_id_customer
WHERE cc.resultado_dictamen = 'ACEPTADO'
ORDER BY d.dispatch_date, lp.id_batch, r.id_reception;

-- ================================================================
-- 5. DML - SUBCONSULTAS (retos del PDF)
-- ================================================================

-- SUB-A. Recepciones sin ninguna prueba de laboratorio (NOT EXISTS, sin LEFT JOIN)
SELECT
    r.id_reception,
    r.reception_date,
    r.liters_delivered,
    r.farm_id_farm AS id_finca
FROM milk_reception r
WHERE NOT EXISTS (
    SELECT 1
    FROM controles_calidad cc
    WHERE cc.id_recepcion = r.id_reception
)
ORDER BY r.reception_date;

-- SUB-B. Productores por encima del promedio general (subconsulta escalar en HAVING)
SELECT
    p.name AS nombre_productor,
    SUM(r.liters_delivered) AS total_litros
FROM producer p
INNER JOIN farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
GROUP BY p.id_producer, p.name
HAVING SUM(r.liters_delivered) > (
    SELECT AVG(total_productor)
    FROM (
        SELECT SUM(r2.liters_delivered) AS total_productor
        FROM milk_reception r2
        GROUP BY r2.farm_producer_id_producer
    ) AS totales
)
ORDER BY total_litros DESC;

-- SUB-C. Fincas por encima del promedio de SU municipio (subconsulta correlacionada)
-- Justificación: el promedio cambia según la zona (Mojana vs. Sabana). La
-- correlación (tf2.municipality = tf.municipality) recalcula el promedio para
-- cada fila usando solo las fincas de su mismo municipio.
WITH total_finca AS (
    SELECT f.id_farm, f.farm_name, f.municipality,
           SUM(r.liters_delivered) AS total_litros
    FROM farm f
    INNER JOIN milk_reception r
            ON r.farm_id_farm = f.id_farm
           AND r.farm_producer_id_producer = f.producer_id_producer
    GROUP BY f.id_farm, f.farm_name, f.municipality
)
SELECT tf.id_farm AS id_finca, tf.farm_name AS nombre_finca,
       tf.municipality AS municipio, tf.total_litros
FROM total_finca tf
WHERE tf.total_litros > (
    SELECT AVG(tf2.total_litros)
    FROM total_finca tf2
    WHERE tf2.municipality = tf.municipality
)
ORDER BY tf.municipality, tf.total_litros DESC;

-- ================================================================
-- 6. CONSULTAS ADICIONALES (JOIN, subconsultas, agregaciones, ventanas)
-- ================================================================
-- 6.1 LEFT JOIN: todos los clientes, tengan o no pedidos
SELECT c.id_customer,c.name,pe.id_order,pe.order_date,pe.order_status,pe.total
FROM customer c LEFT JOIN customer_order pe ON pe.customer_id_customer = c.id_customer
ORDER BY c.id_customer,pe.id_order;

-- 6.2 Pedidos, clientes, detalle, productos y destino del despacho
SELECT pe.id_order,c.name AS cliente,pr.product_name,
       dp.requested_quantity,dp.unit_price,
       dp.requested_quantity * dp.unit_price AS valor_detalle,
       d.destination
FROM customer_order pe
JOIN customer c ON c.id_customer = pe.customer_id_customer
JOIN order_detail dp ON dp.customer_order_id_order = pe.id_order
                    AND dp.customer_order_customer_id_customer = pe.customer_id_customer
JOIN processed_products pr ON pr.id_products = dp.processed_products_id_products
LEFT JOIN dispatches d ON d.id_dispatches = dp.dispatches_id_dispatches
ORDER BY pe.id_order;

-- 6.3 No correlacionada: productos con disponibilidad superior al promedio
SELECT id_products,product_name,available_quantity_kg
FROM processed_products
WHERE available_quantity_kg > (SELECT AVG(available_quantity_kg) FROM processed_products);

-- 6.4 Correlacionada: clientes cuyo total de pedidos supera 200.000
SELECT c.id_customer,c.name
FROM customer c
WHERE (SELECT COALESCE(SUM(pe.total),0) FROM customer_order pe
       WHERE pe.customer_id_customer=c.id_customer) > 200000;

-- 6.5 Litros recibidos por finca (solo fincas con 1.500 L o más)
SELECT f.id_farm,f.farm_name,SUM(r.liters_delivered) AS litros_recibidos,
       ROUND(AVG(r.temperature),1) AS temperatura_promedio
FROM farm f JOIN milk_reception r
 ON r.farm_id_farm=f.id_farm AND r.farm_producer_id_producer=f.producer_id_producer
GROUP BY f.id_farm,f.farm_name
HAVING SUM(r.liters_delivered) >= 1500
ORDER BY litros_recibidos DESC;

-- 6.6 Ventas por estado de pedido
SELECT order_status,COUNT(*) AS numero_pedidos,SUM(total) AS valor_total,
       AVG(total) AS promedio_pedido
FROM customer_order GROUP BY order_status;

-- 6.7 Total recaudado por método de pago
SELECT payment_method,COUNT(*) AS transacciones,SUM(payment_amount) AS total_recaudado
FROM payment WHERE payment_status='PAID'
GROUP BY payment_method;

-- 6.8 Ventana: clasificación de productos por inventario
SELECT id_products,product_name,available_quantity_kg,
       ROW_NUMBER() OVER (ORDER BY available_quantity_kg DESC) AS numero_fila,
       RANK() OVER (ORDER BY available_quantity_kg DESC) AS puesto
FROM processed_products;

-- 6.9 Ventana: ranking de productores según litros recibidos
SELECT productor,litros_totales,
       DENSE_RANK() OVER (ORDER BY litros_totales DESC) AS ranking_productor
FROM (
 SELECT p.id_producer,p.name AS productor,SUM(r.liters_delivered) AS litros_totales
 FROM producer p JOIN farm f ON f.producer_id_producer=p.id_producer
 JOIN milk_reception r ON r.farm_id_farm=f.id_farm
                      AND r.farm_producer_id_producer=f.producer_id_producer
 GROUP BY p.id_producer,p.name
) resumen;

-- 6.10 Módulo de campo: vacas por finca con su último resultado de mastitis
SELECT f.farm_name, c.name AS vaca, c.breed, c.status, m.mammary, m.results AS resultado_mastitis
FROM mydb.cows c
JOIN farm f ON f.id_farm = c.farm_id_farm AND f.producer_id_producer = c.farm_producer_id_producer
JOIN mastitis_details m ON m.id_mastitis = c.mastitis_details_id_mastitis
ORDER BY f.farm_name;

-- 6.11 Módulo de campo: reportes de campo con veterinario y finca
SELECT fr.id_report, fr.date, f.farm_name, v.name AS veterinario, fr.milking_type,
       fr.antibiotic_presence, fr.ambient_humidity
FROM field_report fr
JOIN farm f ON f.id_farm = fr.farm_id_farm
JOIN mydb.veterinarians v ON v.idveterinarians = fr.veterinarians_idveterinarians
ORDER BY fr.date, fr.id_report;

-- ================================================================
-- 7. VALIDACIÓN FINAL
-- ================================================================
SELECT 'Productores' AS entidad, COUNT(*) AS total FROM producer
UNION ALL SELECT 'Fincas',COUNT(*) FROM farm
UNION ALL SELECT 'Recepciones',COUNT(*) FROM milk_reception
UNION ALL SELECT 'Controles de calidad',COUNT(*) FROM controles_calidad
UNION ALL SELECT 'Recepciones sin control',COUNT(*) FROM milk_reception r
        WHERE NOT EXISTS (SELECT 1 FROM controles_calidad c WHERE c.id_recepcion=r.id_reception)
UNION ALL SELECT 'Productos procesados',COUNT(*) FROM processed_products
UNION ALL SELECT 'Pedidos',COUNT(*) FROM customer_order
UNION ALL SELECT 'Vacas',COUNT(*) FROM mydb.cows
UNION ALL SELECT 'Veterinarios',COUNT(*) FROM mydb.veterinarians;
