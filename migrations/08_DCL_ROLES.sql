-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 08 DCL (roles, usuarios, GRANT / REVOKE)
-- Equivale a 08_DCL.sql de MySQL.
-- Ejecutar con un usuario administrador (postgres), DESPUES de los archivos
-- 01 a 07 (GRANT sobre un objeto inexistente falla). Se puede repetir:
-- al inicio borra los roles si ya existían.
-- Las contraseñas son de prueba: cámbialas.
--
-- No confundir con las tablas role / mydb.permission de la base: esas son los
-- roles de NEGOCIO de la aplicación; aquí se crean roles del MOTOR.
--
-- NOTA: los roles pertenecen al SERVIDOR PostgreSQL, no a una base de datos. Por eso
-- el script los crea solo si no existen y siempre los deja con la configuración correcta.
--
-- Cambios respecto a MySQL:
--  * En PostgreSQL usuarios y roles son lo mismo (CREATE ROLE). Un "rol" es
--    NOLOGIN (agrupa permisos) y un "usuario" es LOGIN con contraseña.
--    'usr'@'localhost' no existe; GRANT rol TO usuario reemplaza a
--    GRANT 'rol' TO 'usr'@'localhost' y SET DEFAULT ROLE no hace falta
--    (los permisos del rol se heredan solos).
--  * PostgreSQL exige USAGE sobre el esquema además del permiso sobre la tabla.
--  * Por defecto PUBLIC puede ejecutar cualquier función: se hace REVOKE para
--    que solo ejecute quien reciba GRANT EXECUTE (comportamiento de MySQL).
--  * GRANT sobre "ON sucre_lacteo.*" -> ON ALL TABLES IN SCHEMA sucre_lacteo.
--  * Los procedimientos y funciones de negocio son SECURITY DEFINER (ver
--    06_PROCEDIMIENTOS), igual que en MySQL.
--  * SHOW GRANTS -> consultas a information_schema (al final del archivo).
--  * CURRENT_USER() de MySQL -> current_user en las vistas y session_user
--    dentro del procedimiento SECURITY DEFINER.
-- ================================================================
SET search_path TO sucre_lacteo, mydb, public;

-- ----------------------------------------------------------------
-- 0. Limpieza de roles (para poder repetir el script)
-- ----------------------------------------------------------------
DO $$
DECLARE
    r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        'usr_salud1','usr_laboratorio1','usr_planta1','usr_acopio1',
        'usr_distribucion1','usr_admin1','usr_productor1','usr_cliente1',
        'rol_inspector_sanitario','rol_laboratorio_lacteo','rol_operador_planta',
        'rol_responsable_acopio','rol_responsable_distribucion','rol_administrador',
        'rol_productor_ganadero','rol_cliente']
    LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);   -- quita sus privilegios en ESTA base
            BEGIN
                EXECUTE format('DROP ROLE %I', r);
            EXCEPTION WHEN dependent_objects_still_exist THEN
                -- Los roles son globales del servidor: si todavía tiene privilegios
                -- en OTRA base de datos no se puede borrar. No pasa nada: se conserva
                -- y el archivo 08 lo vuelve a configurar.
                RAISE NOTICE 'El rol % se conserva (tiene permisos en otra base de datos)', r;
            END;
        END IF;
    END LOOP;
END $$;

-- Crea los roles (NOLOGIN) y usuarios (LOGIN + contraseña). Si el rol ya existía
-- (porque no se pudo borrar), solo se le actualizan los atributos.
DO $$
DECLARE
    x RECORD;
BEGIN
    FOR x IN SELECT * FROM (VALUES
        ('rol_inspector_sanitario',     NULL),
        ('rol_laboratorio_lacteo',      NULL),
        ('rol_operador_planta',         NULL),
        ('rol_responsable_acopio',      NULL),
        ('rol_responsable_distribucion',NULL),
        ('rol_administrador',           NULL),
        ('rol_productor_ganadero',      NULL),
        ('rol_cliente',                 NULL),
        ('usr_salud1',        'Salud_Sucre_2026!'),
        ('usr_laboratorio1',  'Lab_Sucre_2026!'),
        ('usr_planta1',       'Planta_Sucre_2026!'),
        ('usr_acopio1',       'Acopio_Sucre_2026!'),
        ('usr_distribucion1', 'Distri_Sucre_2026!'),
        ('usr_admin1',        'Admin_Sucre_2026!'),
        ('usr_productor1',    'Prod_Sucre_2026!'),
        ('usr_cliente1',      'Cli_Sucre_2026!')
    ) AS v(nombre, clave)
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = x.nombre) THEN
            EXECUTE format('CREATE ROLE %I', x.nombre);
        END IF;
        IF x.clave IS NULL THEN
            EXECUTE format('ALTER ROLE %I NOLOGIN', x.nombre);
        ELSE
            EXECUTE format('ALTER ROLE %I LOGIN PASSWORD %L', x.nombre, x.clave);
        END IF;
    END LOOP;
END $$;

-- Nadie ejecuta funciones/procedimientos salvo que se le otorgue
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA sucre_lacteo FROM PUBLIC;

-- ----------------------------------------------------------------
-- DCL-A. Inspector sanitario (Secretaría de Salud / ICA): solo lectura
-- ----------------------------------------------------------------
GRANT USAGE ON SCHEMA sucre_lacteo TO rol_inspector_sanitario;

GRANT SELECT ON sucre_lacteo.milk_reception    TO rol_inspector_sanitario;
GRANT SELECT ON sucre_lacteo.controles_calidad TO rol_inspector_sanitario;
GRANT SELECT ON sucre_lacteo.collection_route  TO rol_inspector_sanitario;

GRANT rol_inspector_sanitario TO usr_salud1;

-- Demostración (en una consulta nueva como postgres):
--   SET ROLE usr_salud1;
--   SELECT id_control, id_recepcion, acidez_dornic, resultado_dictamen
--     FROM sucre_lacteo.controles_calidad LIMIT 5;                 -- PERMITIDA
--   UPDATE sucre_lacteo.controles_calidad SET acidez_dornic = 15.0 WHERE id_control = 1;
--   -- ERROR: permission denied for table controles_calidad
--   SELECT * FROM sucre_lacteo.customer;                           -- ERROR: permission denied
--   RESET ROLE;

-- ----------------------------------------------------------------
-- DCL-B. Laboratorio y operario de planta (separación de funciones)
-- ----------------------------------------------------------------
GRANT USAGE ON SCHEMA sucre_lacteo TO rol_laboratorio_lacteo, rol_operador_planta;

GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.controles_calidad  TO rol_laboratorio_lacteo;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.production_batches TO rol_operador_planta;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.storage_tanks      TO rol_operador_planta;

GRANT rol_laboratorio_lacteo TO usr_laboratorio1;
GRANT rol_operador_planta    TO usr_planta1;

-- Bloqueo de accesos cruzados:
--   SET ROLE usr_laboratorio1;
--   UPDATE sucre_lacteo.controles_calidad SET porcentaje_grasa = 3.6 WHERE id_control = 1;      -- PERMITIDA
--   UPDATE sucre_lacteo.production_batches SET batch_status = 'IN_PROCESS' WHERE id_batch = 1;  -- ERROR permission denied
--   RESET ROLE;
--   SET ROLE usr_planta1;
--   UPDATE sucre_lacteo.production_batches SET batch_status = 'IN_PROCESS' WHERE id_batch = 1;  -- PERMITIDA
--   UPDATE sucre_lacteo.controles_calidad SET acidez_dornic = 15.0 WHERE id_control = 1;        -- ERROR permission denied
--   RESET ROLE;

-- ----------------------------------------------------------------
-- DCL-C. REVOKE DELETE sobre milk_reception al rol de planta
-- Se reproduce el permiso defectuoso y luego se retira.
-- ----------------------------------------------------------------
GRANT SELECT, DELETE ON sucre_lacteo.milk_reception TO rol_operador_planta;

-- Antes del REVOKE: debe aparecer DELETE
SELECT grantee, table_name, privilege_type
  FROM information_schema.table_privileges
 WHERE grantee = 'rol_operador_planta' AND table_name = 'milk_reception'
 ORDER BY privilege_type;

REVOKE DELETE ON sucre_lacteo.milk_reception FROM rol_operador_planta;

-- Verificación en el diccionario de datos: ya no aparece DELETE
SELECT grantee, table_name, privilege_type
  FROM information_schema.table_privileges
 WHERE grantee = 'rol_operador_planta' AND table_name = 'milk_reception'
 ORDER BY privilege_type;

-- Intento de borrado rechazado:
--   SET ROLE usr_planta1;
--   DELETE FROM sucre_lacteo.milk_reception WHERE id_reception = 72;
--   -- ERROR: permission denied for table milk_reception
--   RESET ROLE;
-- Además, aunque alguien tuviera el permiso, la FK fk_controles_recepciones
-- (ON DELETE RESTRICT) impide borrar una recepción que ya tiene control de calidad.

-- ----------------------------------------------------------------
-- DCL-D. Ejecución de procedimientos y funciones (son SECURITY DEFINER:
-- el usuario solo necesita EXECUTE, no permisos sobre las tablas que modifican).
-- ----------------------------------------------------------------
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_registrar_control_calidad      TO rol_laboratorio_lacteo;
GRANT EXECUTE ON FUNCTION  sucre_lacteo.fn_validar_aptitud_pasteurizacion TO rol_laboratorio_lacteo;
GRANT SELECT ON sucre_lacteo.milk_reception TO rol_laboratorio_lacteo;   -- ver qué entregas analizar
GRANT SELECT ON sucre_lacteo.v_entregas_pendientes_laboratorio TO rol_laboratorio_lacteo;

GRANT EXECUTE ON FUNCTION sucre_lacteo.fn_capacidad_disponible_tanque TO rol_operador_planta;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.processed_products TO rol_operador_planta;
GRANT SELECT, INSERT ON sucre_lacteo.lote_recepcion TO rol_operador_planta;
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_registrar_producto TO rol_operador_planta;

-- ----------------------------------------------------------------
-- DCL-E. Roles adicionales del modelo de negocio (propuesta del equipo)
-- ----------------------------------------------------------------
GRANT USAGE ON SCHEMA sucre_lacteo TO rol_responsable_acopio;
GRANT SELECT ON sucre_lacteo.farm             TO rol_responsable_acopio;
GRANT SELECT ON sucre_lacteo.producer         TO rol_responsable_acopio;
GRANT SELECT ON sucre_lacteo.collection_route TO rol_responsable_acopio;
GRANT SELECT ON sucre_lacteo.vehicle          TO rol_responsable_acopio;
GRANT SELECT ON sucre_lacteo.driver           TO rol_responsable_acopio;
GRANT SELECT, INSERT, UPDATE, DELETE ON sucre_lacteo.milk_reception TO rol_responsable_acopio;
GRANT SELECT, UPDATE ON sucre_lacteo.storage_tanks TO rol_responsable_acopio;
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_registrar_recepcion_leche TO rol_responsable_acopio;
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_procesar_acopio_integral  TO rol_responsable_acopio;
GRANT EXECUTE ON FUNCTION  sucre_lacteo.fn_capacidad_disponible_tanque TO rol_responsable_acopio;
GRANT SELECT ON sucre_lacteo.v_entregas_pendientes_laboratorio TO rol_responsable_acopio;

GRANT USAGE ON SCHEMA sucre_lacteo TO rol_responsable_distribucion;
GRANT SELECT ON sucre_lacteo.processed_products   TO rol_responsable_distribucion;
GRANT SELECT ON sucre_lacteo.production_batches   TO rol_responsable_distribucion;
GRANT SELECT ON sucre_lacteo.customer             TO rol_responsable_distribucion;
GRANT SELECT ON sucre_lacteo.address              TO rol_responsable_distribucion;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.dispatches          TO rol_responsable_distribucion;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.product_dispatches  TO rol_responsable_distribucion;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.customer_order      TO rol_responsable_distribucion;
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.order_detail        TO rol_responsable_distribucion;
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_crear_pedido TO rol_responsable_distribucion;

-- Administrador: único con DELETE (trazabilidad, regla 9) y gestión de seguridad
GRANT USAGE ON SCHEMA sucre_lacteo, mydb TO rol_administrador;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA sucre_lacteo TO rol_administrador;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA sucre_lacteo TO rol_administrador;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA mydb TO rol_administrador;

GRANT rol_responsable_acopio       TO usr_acopio1;
GRANT rol_responsable_distribucion TO usr_distribucion1;
GRANT rol_administrador            TO usr_admin1;

-- ================================================================
-- DCL-F. Roles EXTERNOS: productor y cliente
-- Roles de SOLO LECTURA sobre VISTAS filtradas por usuario. Se usa una tabla
-- de enlace (usuario de BD -> productor/cliente) y vistas que comparan con
-- current_user. Las vistas corren con los permisos de su dueño, por eso el
-- rol no necesita permiso sobre las tablas base.
-- (La columna se llama usuario_mysql como en el modelo original.)
-- ================================================================
CREATE TABLE IF NOT EXISTS usuario_externo (
  usuario_mysql VARCHAR(80) NOT NULL,
  id_productor  INT NULL DEFAULT NULL,   -- producer.id_producer
  id_cliente    INT NULL DEFAULT NULL,   -- customer.id_customer
  CONSTRAINT pk_usuario_externo PRIMARY KEY (usuario_mysql),
  CONSTRAINT chk_usuario_externo CHECK (
     (id_productor IS NOT NULL AND id_cliente IS NULL)
  OR (id_productor IS NULL AND id_cliente IS NOT NULL))
);

INSERT INTO usuario_externo (usuario_mysql, id_productor) VALUES ('usr_productor1', 1)
  ON CONFLICT (usuario_mysql) DO NOTHING;
INSERT INTO usuario_externo (usuario_mysql, id_cliente)   VALUES ('usr_cliente1', 1)
  ON CONFLICT (usuario_mysql) DO NOTHING;

CREATE OR REPLACE VIEW v_mis_entregas AS
SELECT r.id_reception AS id_recepcion, r.reception_date AS fecha_recepcion,
       f.farm_name AS nombre_finca, r.liters_delivered AS litros_entregados,
       r.estado_recepcion, r.clasificacion_leche,
       cc.acidez_dornic, cc.porcentaje_grasa, cc.porcentaje_proteina, cc.resultado_dictamen
FROM milk_reception r
INNER JOIN farm f ON f.id_farm = r.farm_id_farm
                 AND f.producer_id_producer = r.farm_producer_id_producer
INNER JOIN usuario_externo u ON u.id_productor = f.producer_id_producer
                            AND u.usuario_mysql = current_user::TEXT
LEFT JOIN controles_calidad cc ON cc.id_recepcion = r.id_reception;

CREATE OR REPLACE VIEW v_mis_liquidaciones AS
SELECT l.id_settlement AS id_liquidacion, l.start_date AS fecha_inicio, l.end_date AS fecha_fin,
       l.total_liters AS total_litros, l.total_amount_payable AS valor_total_pagar,
       l.payment_status AS estado_pago
FROM producer_settlement l
INNER JOIN usuario_externo u ON u.id_productor = l.producer_id_producer
                            AND u.usuario_mysql = current_user::TEXT;

CREATE OR REPLACE VIEW v_mis_pedidos AS
SELECT p.id_order AS id_pedido, p.order_date AS fecha_pedido, p.order_status AS estado_pedido, p.total
FROM customer_order p
INNER JOIN usuario_externo u ON u.id_cliente = p.customer_id_customer
                            AND u.usuario_mysql = current_user::TEXT;

CREATE OR REPLACE VIEW v_catalogo_productos AS
SELECT id_products AS id_productos, product_name AS nombre_producto,
       available_quantity_kg AS cantidad_disponible_kg
FROM processed_products
WHERE available_quantity_kg > 0;

-- El cliente solicita pedidos SOLO a su nombre (el id no se recibe por parámetro).
-- Dentro de un procedimiento SECURITY DEFINER, current_user es el dueño; por eso se
-- usa session_user, que es quien abrió la conexión (equivale al USER() de MySQL).
CREATE OR REPLACE PROCEDURE sp_cliente_solicitar_pedido(
    IN  p_total            NUMERIC(14,2),
    OUT p_id_pedido_creado INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = sucre_lacteo, mydb, public
AS $$
DECLARE
    v_cliente INT := NULL;
BEGIN
    SELECT id_cliente INTO v_cliente
      FROM usuario_externo
     WHERE usuario_mysql = session_user::TEXT;

    IF v_cliente IS NULL THEN
        RAISE EXCEPTION 'Usuario no registrado como cliente' USING ERRCODE = '45000';
    END IF;

    CALL sp_crear_pedido(v_cliente, p_total, p_id_pedido_creado);
END;
$$;
REVOKE EXECUTE ON PROCEDURE sp_cliente_solicitar_pedido FROM PUBLIC;

GRANT USAGE ON SCHEMA sucre_lacteo TO rol_productor_ganadero;
GRANT SELECT ON sucre_lacteo.v_mis_entregas      TO rol_productor_ganadero;
GRANT SELECT ON sucre_lacteo.v_mis_liquidaciones TO rol_productor_ganadero;

GRANT USAGE ON SCHEMA sucre_lacteo TO rol_cliente;
GRANT SELECT ON sucre_lacteo.v_mis_pedidos         TO rol_cliente;
GRANT SELECT ON sucre_lacteo.v_catalogo_productos  TO rol_cliente;
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_cliente_solicitar_pedido TO rol_cliente;

GRANT rol_productor_ganadero TO usr_productor1;
GRANT rol_cliente            TO usr_cliente1;

-- El administrador (rol_administrador) también recibe la tabla/vistas nuevas
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA sucre_lacteo TO rol_administrador;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA sucre_lacteo TO rol_administrador;

-- ----------------------------------------------------------------
-- Consultar permisos asignados (equivalente a SHOW GRANTS)
-- ----------------------------------------------------------------
-- Privilegios sobre tablas y vistas, por rol
SELECT grantee, table_schema, table_name, string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privilegios
FROM information_schema.table_privileges
WHERE grantee LIKE 'rol\_%'
GROUP BY grantee, table_schema, table_name
ORDER BY grantee, table_name;

-- Privilegios de ejecución (procedimientos y funciones), por rol
SELECT grantee, routine_name, privilege_type
FROM information_schema.routine_privileges
WHERE grantee LIKE 'rol\_%' AND routine_schema = 'sucre_lacteo'
ORDER BY grantee, routine_name;

-- Qué rol tiene cada usuario
SELECT u.rolname AS usuario, r.rolname AS rol
FROM pg_auth_members m
JOIN pg_roles u ON u.oid = m.member
JOIN pg_roles r ON r.oid = m.roleid
WHERE u.rolname LIKE 'usr\_%'
ORDER BY u.rolname;
