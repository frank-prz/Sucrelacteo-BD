-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 05 FUNCIONES
-- Equivale a 05_functions.sql de MySQL.
-- Ejecutar DESPUES de 04_VISTAS.sql.
--
-- Cambios respecto a MySQL:
--  * DELIMITER // ... END // no existe: el cuerpo va entre $$ ... $$ (PL/pgSQL).
--  * "SET search_path" en cada función: así funciona igual sin importar el
--    search_path de quien la llame (importante para los roles del DCL).
--  * El DECLARE ... HANDLER FOR NOT FOUND / SQLEXCEPTION de MySQL se convierte
--    en IF NOT FOUND y EXCEPTION WHEN OTHERS (que es justo lo que pedía el enunciado).
--  * Las funciones SQL llevan ::NUMERIC(14,2) en el resultado para conservar los 2 decimales
--    (PostgreSQL no aplica la precisión declarada en RETURNS por sí sola).
--  * En PostgreSQL entero / entero da entero (7/10 = 0); por eso se castea a NUMERIC
--    en la tasa de aceptación.
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- ----------------------------------------------------------------
-- FUNCION-A. Litros disponibles en un tanque (capacidad - contenido)
-- Si el tanque no existe retorna 0.00
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_capacidad_disponible_tanque(p_id_tanque INT)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
STABLE
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_disponible NUMERIC(12,2) := NULL;
BEGIN
    SELECT capacity_liters - current_content_liters
      INTO v_disponible
      FROM storage_tanks
     WHERE id_tank = p_id_tanque
     LIMIT 1;

    RETURN COALESCE(v_disponible, 0.00);
END;
$$;

-- ----------------------------------------------------------------
-- FUNCION-B. Tasa de aceptación de un productor (%)
-- (entregas ACEPTADAS / entregas totales del productor) x 100
-- Las entregas totales incluyen las pendientes. Sin entregas devuelve 0.00.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_tasa_aceptacion_productor(p_id_productor INT)
RETURNS NUMERIC(5,2)
LANGUAGE plpgsql
STABLE
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_totales   INT := 0;
    v_aceptadas INT := 0;
BEGIN
    SELECT COUNT(*),
           COALESCE(SUM(CASE WHEN estado_recepcion = 'ACEPTADA' THEN 1 ELSE 0 END), 0)
      INTO v_totales, v_aceptadas
      FROM milk_reception
     WHERE farm_producer_id_producer = p_id_productor;

    IF v_totales = 0 THEN
        RETURN 0.00;
    END IF;

    RETURN ROUND(v_aceptadas::NUMERIC / v_totales * 100, 2);
END;
$$;

-- ----------------------------------------------------------------
-- FUNCION-C. Aptitud para pasteurización de bolsa
-- Reglas (parametrizables; el enunciado no da los umbrales):
--   dictamen RECHAZADO o acidez > 18.0 Dornic ........ LECHE_NO_CONFORME
--   acidez 14.0-18.0 y grasa 3.0-4.5 % ............... APTO_PASTEURIZACION
--   acidez baja (< 14.0) o grasa fuera de rango ...... APTO_SOLO_QUESERIA
-- Si la recepción no existe o no tiene control: 'SIN_EVALUACION'
-- (EXCEPTION WHEN OTHERS, como pide el enunciado).
-- Si hay varios controles se usa el más reciente.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_validar_aptitud_pasteurizacion(p_id_recepcion INT)
RETURNS VARCHAR(30)
LANGUAGE plpgsql
STABLE
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_acidez   NUMERIC(4,1);
    v_grasa    NUMERIC(4,2);
    v_dictamen VARCHAR(10);
BEGIN
    SELECT acidez_dornic, porcentaje_grasa, resultado_dictamen
      INTO v_acidez, v_grasa, v_dictamen
      FROM controles_calidad
     WHERE id_recepcion = p_id_recepcion
     ORDER BY id_control DESC
     LIMIT 1;

    IF NOT FOUND THEN
        RETURN 'SIN_EVALUACION';
    END IF;

    IF v_dictamen = 'RECHAZADO' OR v_acidez > 18.0 THEN
        RETURN 'LECHE_NO_CONFORME';
    END IF;

    IF v_acidez BETWEEN 14.0 AND 18.0 AND v_grasa BETWEEN 3.0 AND 4.5 THEN
        RETURN 'APTO_PASTEURIZACION';
    END IF;

    RETURN 'APTO_SOLO_QUESERIA';
EXCEPTION
    WHEN OTHERS THEN
        RETURN 'SIN_EVALUACION';
END;
$$;

-- ----------------------------------------------------------------
-- FUNCIONES ADICIONALES (versión original del equipo)
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_calcular_subtotal(p_cantidad NUMERIC(10,2), p_precio NUMERIC(12,2))
RETURNS NUMERIC(14,2)
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT (p_cantidad * p_precio)::NUMERIC(14,2);
$$;

CREATE OR REPLACE FUNCTION fn_calcular_total_impuesto(p_subtotal NUMERIC(14,2), p_impuesto NUMERIC(5,2))
RETURNS NUMERIC(14,2)
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT (p_subtotal + (p_subtotal * p_impuesto / 100))::NUMERIC(14,2);
$$;

-- Pruebas rápidas (más pruebas en 10_PRUEBAS.sql)
SELECT fn_capacidad_disponible_tanque(1)      AS disponible_tanque_1,
       fn_capacidad_disponible_tanque(999)    AS tanque_inexistente,
       fn_tasa_aceptacion_productor(3)        AS tasa_productor_3,
       fn_validar_aptitud_pasteurizacion(1)   AS aptitud_recepcion_1,
       fn_validar_aptitud_pasteurizacion(999) AS recepcion_inexistente,
       fn_calcular_subtotal(10, 5000)         AS subtotal,
       fn_calcular_total_impuesto(100000, 19) AS total_con_iva;
