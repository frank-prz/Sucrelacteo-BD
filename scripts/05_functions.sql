-- ================================================================
-- SUCRE_LACTEO - FUNCIONES DEFINIDAS POR EL USUARIO  [VERSION ESQUEMA EN]
-- Ejecutar despues de SUCRELACTEO_EN.sql, 02_DDL_RETOS y 03_DML.
-- En MySQL NUMERIC es sinonimo de DECIMAL. El bloque
-- "EXCEPTION WHEN OTHERS" del enunciado es de PL/pgSQL/Oracle; en MySQL
-- se implementa con DECLARE ... HANDLER.
-- ================================================================
USE sucre_lacteo;

-- ----------------------------------------------------------------
-- FUNCION-A. Litros disponibles en un tanque (capacidad - contenido)
-- Si el tanque no existe retorna 0.00
-- ----------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_capacidad_disponible_tanque;
DELIMITER //
CREATE FUNCTION fn_capacidad_disponible_tanque(p_id_tanque INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_disponible DECIMAL(12,2) DEFAULT NULL;

    SELECT capacity_liters - current_content_liters
      INTO v_disponible
      FROM storage_tanks
     WHERE id_tank = p_id_tanque
     LIMIT 1;

    RETURN COALESCE(v_disponible, 0.00);
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- FUNCION-B. Tasa de aceptacion de un productor (%)
-- (entregas ACEPTADAS / entregas totales del productor) x 100
-- Las entregas totales incluyen las pendientes, tal como lo indica la
-- formula del enunciado. Sin entregas devuelve 0.00.
-- ----------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_tasa_aceptacion_productor;
DELIMITER //
CREATE FUNCTION fn_tasa_aceptacion_productor(p_id_productor INT)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE v_totales   INT DEFAULT 0;
    DECLARE v_aceptadas INT DEFAULT 0;

    SELECT COUNT(*),
           COALESCE(SUM(CASE WHEN estado_recepcion = 'ACEPTADA' THEN 1 ELSE 0 END), 0)
      INTO v_totales, v_aceptadas
      FROM milk_reception
     WHERE farm_producer_id_producer = p_id_productor;

    IF v_totales = 0 THEN
        RETURN 0.00;
    END IF;

    RETURN ROUND(v_aceptadas / v_totales * 100, 2);
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- FUNCION-C. Aptitud para pasteurizacion de bolsa
-- Reglas (parametrizables; el enunciado no da los umbrales):
--   dictamen RECHAZADO o acidez > 18.0 Dornic ........ LECHE_NO_CONFORME
--   acidez 14.0-18.0 y grasa 3.0-4.5 % ............... APTO_PASTEURIZACION
--   acidez baja (< 14.0) o grasa fuera de rango ...... APTO_SOLO_QUESERIA
-- Si la recepcion no existe o no tiene control: 'SIN_EVALUACION'
-- (handler equivalente a EXCEPTION WHEN OTHERS).
-- Si hay varios controles se usa el mas reciente.
-- ----------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_validar_aptitud_pasteurizacion;
DELIMITER //
CREATE FUNCTION fn_validar_aptitud_pasteurizacion(p_id_recepcion INT)
RETURNS VARCHAR(30)
READS SQL DATA
BEGIN
    DECLARE v_acidez   DECIMAL(4,1);
    DECLARE v_grasa    DECIMAL(4,2);
    DECLARE v_dictamen VARCHAR(10);

    DECLARE EXIT HANDLER FOR NOT FOUND   RETURN 'SIN_EVALUACION';
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN 'SIN_EVALUACION';

    SELECT acidez_dornic, porcentaje_grasa, resultado_dictamen
      INTO v_acidez, v_grasa, v_dictamen
      FROM controles_calidad
     WHERE id_recepcion = p_id_recepcion
     ORDER BY id_control DESC
     LIMIT 1;

    IF v_dictamen = 'RECHAZADO' OR v_acidez > 18.0 THEN
        RETURN 'LECHE_NO_CONFORME';
    END IF;

    IF v_acidez BETWEEN 14.0 AND 18.0 AND v_grasa BETWEEN 3.0 AND 4.5 THEN
        RETURN 'APTO_PASTEURIZACION';
    END IF;

    RETURN 'APTO_SOLO_QUESERIA';
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- FUNCIONES ADICIONALES (version original del equipo; no dependen del esquema)
-- ----------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_calcular_subtotal;
DELIMITER //
CREATE FUNCTION fn_calcular_subtotal(p_cantidad DECIMAL(10,2), p_precio DECIMAL(12,2))
RETURNS DECIMAL(14,2)
DETERMINISTIC
BEGIN
    RETURN p_cantidad * p_precio;
END //
DELIMITER ;

DROP FUNCTION IF EXISTS fn_calcular_total_impuesto;
DELIMITER //
CREATE FUNCTION fn_calcular_total_impuesto(p_subtotal DECIMAL(14,2), p_impuesto DECIMAL(5,2))
RETURNS DECIMAL(14,2)
DETERMINISTIC
BEGIN
    RETURN p_subtotal + (p_subtotal * p_impuesto / 100);
END //
DELIMITER ;

-- Pruebas rapidas (mas pruebas en 10_PRUEBAS.sql)
SELECT fn_capacidad_disponible_tanque(1)   AS disponible_tanque_1,
       fn_capacidad_disponible_tanque(999) AS tanque_inexistente,
       fn_tasa_aceptacion_productor(3)     AS tasa_productor_3,
       fn_validar_aptitud_pasteurizacion(1)   AS aptitud_recepcion_1,
       fn_validar_aptitud_pasteurizacion(999) AS recepcion_inexistente,
       fn_calcular_subtotal(10, 5000)         AS subtotal,
       fn_calcular_total_impuesto(100000, 19) AS total_con_iva;
