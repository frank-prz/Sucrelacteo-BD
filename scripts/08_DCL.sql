-- ================================================================
-- SUCRE_LACTEO - DCL (roles, usuarios, GRANT / REVOKE)  [VERSION ESQUEMA EN]
-- Ejecutar con un usuario administrador (root), DESPUES de que existan
-- todas las tablas, vistas, funciones y procedimientos (GRANT sobre un
-- objeto inexistente falla). Orden: SUCRELACTEO_EN, 02_DDL_RETOS, 03_DML,
-- 04_views, 05_functions, 06_procedures, 07_triggers y por ultimo este archivo.
-- MySQL 8.0+ (CREATE ROLE). Las contrasenas son de prueba: cambiarlas.
--
-- No confundir con las tablas `role` / `mydb.Permission` de la base: esas son
-- los roles de NEGOCIO de la aplicacion; aqui se crean roles del MOTOR.
-- Se reemplazan los roles genericos anteriores (rol_lectura, rol_escritura,
-- rol_admin): rol_escritura tenia DELETE sobre todo el esquema, incluidas
-- las recepciones, lo que contradice la regla de trazabilidad.
--
-- Cambios por el esquema nuevo:
--  * Tablas renombradas (milk_reception, collection_route, storage_tanks...).
--  * rol_administrador tambien recibe permisos sobre el esquema `mydb`
--    (Cows, Veterinarians, Permission, Permission_has_role), que ahora
--    forma parte del modelo.
-- ================================================================
USE sucre_lacteo;

-- ----------------------------------------------------------------
-- DCL-A. Inspector sanitario (Secretaria de Salud / ICA): solo lectura
-- ----------------------------------------------------------------
CREATE ROLE IF NOT EXISTS 'rol_inspector_sanitario';

GRANT SELECT ON sucre_lacteo.milk_reception    TO 'rol_inspector_sanitario';
GRANT SELECT ON sucre_lacteo.controles_calidad TO 'rol_inspector_sanitario';
GRANT SELECT ON sucre_lacteo.collection_route  TO 'rol_inspector_sanitario';

CREATE USER IF NOT EXISTS 'usr_salud1'@'localhost' IDENTIFIED BY 'Salud_Sucre_2026!';
GRANT 'rol_inspector_sanitario' TO 'usr_salud1'@'localhost';
SET DEFAULT ROLE 'rol_inspector_sanitario' TO 'usr_salud1'@'localhost';

-- Demostracion (abrir una sesion como usr_salud1: mysql -u usr_salud1 -p):
--   USE sucre_lacteo;
--   SELECT id_control, id_recepcion, acidez_dornic, resultado_dictamen
--     FROM controles_calidad LIMIT 5;                  -- PERMITIDA
--   UPDATE controles_calidad SET acidez_dornic = 15.0 WHERE id_control = 1;
--   -- ERROR 1142 (42000): UPDATE command denied to user 'usr_salud1'@'localhost'
--   SELECT * FROM customer;                             -- ERROR 1142 (sin permiso)

-- ----------------------------------------------------------------
-- DCL-B. Laboratorio y operario de planta (separacion de funciones)
-- Se agrega SELECT sobre las MISMAS tablas porque MySQL exige SELECT para
-- evaluar el WHERE de un UPDATE. No amplia el acceso a otras tablas.
-- ----------------------------------------------------------------
CREATE ROLE IF NOT EXISTS 'rol_laboratorio_lacteo';
CREATE ROLE IF NOT EXISTS 'rol_operador_planta';

GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.controles_calidad TO 'rol_laboratorio_lacteo';

GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.production_batches TO 'rol_operador_planta';
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.storage_tanks      TO 'rol_operador_planta';

CREATE USER IF NOT EXISTS 'usr_laboratorio1'@'localhost' IDENTIFIED BY 'Lab_Sucre_2026!';
CREATE USER IF NOT EXISTS 'usr_planta1'@'localhost'      IDENTIFIED BY 'Planta_Sucre_2026!';

GRANT 'rol_laboratorio_lacteo' TO 'usr_laboratorio1'@'localhost';
GRANT 'rol_operador_planta'    TO 'usr_planta1'@'localhost';

SET DEFAULT ROLE 'rol_laboratorio_lacteo' TO 'usr_laboratorio1'@'localhost';
SET DEFAULT ROLE 'rol_operador_planta'    TO 'usr_planta1'@'localhost';

-- Bloqueo de accesos cruzados (una sesion por usuario):
--   Como usr_laboratorio1
--     UPDATE controles_calidad SET porcentaje_grasa = 3.6 WHERE id_control = 1;       -- PERMITIDA
--     UPDATE production_batches SET batch_status = 'IN_PROCESS' WHERE id_batch = 1;   -- ERROR 1142
--   Como usr_planta1
--     UPDATE production_batches SET batch_status = 'IN_PROCESS' WHERE id_batch = 1;   -- PERMITIDA
--     UPDATE controles_calidad SET acidez_dornic = 15.0 WHERE id_control = 1;         -- ERROR 1142

-- ----------------------------------------------------------------
-- DCL-C. REVOKE DELETE sobre milk_reception al rol de planta
-- Escenario del enunciado: el perfil de planta TENIA el permiso. Se
-- reproduce el permiso defectuoso y luego se retira (en MySQL, REVOKE de
-- un privilegio que nunca se otorgo da error 1147).
-- ----------------------------------------------------------------
GRANT SELECT, DELETE ON sucre_lacteo.milk_reception TO 'rol_operador_planta';

-- Antes del REVOKE: debe aparecer DELETE
SELECT GRANTEE, TABLE_NAME, PRIVILEGE_TYPE
  FROM information_schema.TABLE_PRIVILEGES
 WHERE GRANTEE LIKE '%rol_operador_planta%' AND TABLE_NAME = 'milk_reception';

REVOKE DELETE ON sucre_lacteo.milk_reception FROM 'rol_operador_planta';

-- Verificacion en el diccionario de datos: ya no aparece DELETE
SELECT GRANTEE, TABLE_NAME, PRIVILEGE_TYPE
  FROM information_schema.TABLE_PRIVILEGES
 WHERE GRANTEE LIKE '%rol_operador_planta%' AND TABLE_NAME = 'milk_reception';

-- Otra via (tabla de privilegios del motor; requiere privilegios sobre mysql):
SELECT User, Db, Table_name, Table_priv
  FROM mysql.tables_priv
 WHERE User = 'rol_operador_planta' AND Table_name = 'milk_reception';

SHOW GRANTS FOR 'rol_operador_planta';

-- Intento de borrado rechazado (sesion como usr_planta1):
--   DELETE FROM milk_reception WHERE id_reception = 72;
--   -- ERROR 1142 (42000): DELETE command denied to user 'usr_planta1'@'localhost'
--   -- for table 'milk_reception'
-- Ademas, aunque alguien tuviera el permiso, la FK
-- fk_controles_recepciones (ON DELETE RESTRICT) impide borrar una
-- recepcion que ya tiene control de calidad.

-- ----------------------------------------------------------------
-- DCL-D. Ejecucion de procedimientos y funciones (los procedimientos
-- usan SQL SECURITY DEFINER: el usuario solo necesita EXECUTE, no
-- permisos directos sobre las tablas que el procedimiento modifica).
-- ----------------------------------------------------------------
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_registrar_control_calidad TO 'rol_laboratorio_lacteo';
GRANT EXECUTE ON FUNCTION  sucre_lacteo.fn_validar_aptitud_pasteurizacion TO 'rol_laboratorio_lacteo';
GRANT SELECT ON sucre_lacteo.milk_reception TO 'rol_laboratorio_lacteo';   -- ver que entregas analizar
GRANT SELECT ON sucre_lacteo.v_entregas_pendientes_laboratorio TO 'rol_laboratorio_lacteo';

GRANT EXECUTE ON FUNCTION sucre_lacteo.fn_capacidad_disponible_tanque TO 'rol_operador_planta';
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.processed_products TO 'rol_operador_planta';
GRANT SELECT, INSERT ON sucre_lacteo.lote_recepcion TO 'rol_operador_planta';
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_registrar_producto TO 'rol_operador_planta';

-- ----------------------------------------------------------------
-- DCL-E. Roles adicionales del modelo de negocio (propuesta del equipo)
-- ----------------------------------------------------------------
CREATE ROLE IF NOT EXISTS 'rol_responsable_acopio';
GRANT SELECT ON sucre_lacteo.Farm             TO 'rol_responsable_acopio';
GRANT SELECT ON sucre_lacteo.producer         TO 'rol_responsable_acopio';
GRANT SELECT ON sucre_lacteo.collection_route TO 'rol_responsable_acopio';
GRANT SELECT ON sucre_lacteo.vehicle          TO 'rol_responsable_acopio';
GRANT SELECT ON sucre_lacteo.driver           TO 'rol_responsable_acopio';
GRANT SELECT, INSERT, UPDATE, DELETE ON sucre_lacteo.milk_reception TO 'rol_responsable_acopio';
GRANT SELECT, UPDATE ON sucre_lacteo.storage_tanks TO 'rol_responsable_acopio';
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_registrar_recepcion_leche TO 'rol_responsable_acopio';
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_procesar_acopio_integral  TO 'rol_responsable_acopio';
GRANT EXECUTE ON FUNCTION  sucre_lacteo.fn_capacidad_disponible_tanque TO 'rol_responsable_acopio';
GRANT SELECT ON sucre_lacteo.v_entregas_pendientes_laboratorio TO 'rol_responsable_acopio';

CREATE ROLE IF NOT EXISTS 'rol_responsable_distribucion';
GRANT SELECT ON sucre_lacteo.processed_products   TO 'rol_responsable_distribucion';
GRANT SELECT ON sucre_lacteo.production_batches   TO 'rol_responsable_distribucion';
GRANT SELECT ON sucre_lacteo.customer             TO 'rol_responsable_distribucion';
GRANT SELECT ON sucre_lacteo.address              TO 'rol_responsable_distribucion';
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.dispatches          TO 'rol_responsable_distribucion';
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.product_dispatches  TO 'rol_responsable_distribucion';
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.customer_order      TO 'rol_responsable_distribucion';
GRANT SELECT, INSERT, UPDATE ON sucre_lacteo.order_detail        TO 'rol_responsable_distribucion';
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_crear_pedido TO 'rol_responsable_distribucion';

-- Administrador: unico con DELETE (trazabilidad, regla 9) y gestion de seguridad
CREATE ROLE IF NOT EXISTS 'rol_administrador';
GRANT SELECT, INSERT, UPDATE, DELETE ON sucre_lacteo.* TO 'rol_administrador';
GRANT EXECUTE ON sucre_lacteo.* TO 'rol_administrador';
-- NUEVO: el esquema mydb (Cows, Veterinarians, Permission, Permission_has_role)
GRANT SELECT, INSERT, UPDATE, DELETE ON mydb.* TO 'rol_administrador';

CREATE USER IF NOT EXISTS 'usr_acopio1'@'localhost' IDENTIFIED BY 'Acopio_Sucre_2026!';
CREATE USER IF NOT EXISTS 'usr_distribucion1'@'localhost' IDENTIFIED BY 'Distri_Sucre_2026!';
CREATE USER IF NOT EXISTS 'usr_admin1'@'localhost' IDENTIFIED BY 'Admin_Sucre_2026!';
GRANT 'rol_responsable_acopio'       TO 'usr_acopio1'@'localhost';
GRANT 'rol_responsable_distribucion' TO 'usr_distribucion1'@'localhost';
GRANT 'rol_administrador'            TO 'usr_admin1'@'localhost';
SET DEFAULT ROLE 'rol_responsable_acopio'       TO 'usr_acopio1'@'localhost';
SET DEFAULT ROLE 'rol_responsable_distribucion' TO 'usr_distribucion1'@'localhost';
SET DEFAULT ROLE 'rol_administrador'            TO 'usr_admin1'@'localhost';

-- ----------------------------------------------------------------
-- Consultar permisos asignados
-- ----------------------------------------------------------------
SHOW GRANTS FOR 'rol_responsable_acopio';
SHOW GRANTS FOR 'rol_responsable_distribucion';
SHOW GRANTS FOR 'rol_administrador';
SHOW GRANTS FOR 'rol_inspector_sanitario';
SHOW GRANTS FOR 'rol_laboratorio_lacteo';
SHOW GRANTS FOR 'rol_operador_planta';
SHOW GRANTS FOR 'usr_salud1'@'localhost' USING 'rol_inspector_sanitario';
SHOW GRANTS FOR 'usr_laboratorio1'@'localhost' USING 'rol_laboratorio_lacteo';
SHOW GRANTS FOR 'usr_planta1'@'localhost' USING 'rol_operador_planta';


-- ================================================================
-- DCL-F. Roles EXTERNOS pedidos en la asesoria: productor y cliente
-- Modulo productor: Recepcion (solo sus entregas) y Liquidacion.
-- Modulo cliente:   Distribucion/Ventas (solo sus pedidos).
-- Son roles de SOLO LECTURA sobre VISTAS filtradas por usuario:
-- MySQL no tiene seguridad por fila, asi que el filtro se hace con una
-- tabla de enlace (usuario MySQL -> productor/cliente) y vistas que
-- comparan con CURRENT_USER(). Las vistas son SQL SECURITY DEFINER, por
-- eso el rol no necesita permiso sobre las tablas base.
-- ================================================================
CREATE TABLE IF NOT EXISTS usuario_externo (
  usuario_mysql VARCHAR(80) NOT NULL,
  id_productor  INT NULL DEFAULT NULL,   -- producer.id_producer
  id_cliente    INT NULL DEFAULT NULL,   -- customer.id_customer
  PRIMARY KEY (usuario_mysql),
  CONSTRAINT chk_usuario_externo CHECK (
     (id_productor IS NOT NULL AND id_cliente IS NULL)
  OR (id_productor IS NULL AND id_cliente IS NOT NULL))
) ENGINE=InnoDB;

INSERT IGNORE INTO usuario_externo (usuario_mysql, id_productor) VALUES ('usr_productor1', 1);
INSERT IGNORE INTO usuario_externo (usuario_mysql, id_cliente)   VALUES ('usr_cliente1', 1);

CREATE OR REPLACE VIEW v_mis_entregas AS
SELECT r.id_reception AS id_recepcion, r.reception_date AS fecha_recepcion,
       f.farm_name AS nombre_finca, r.liters_delivered AS litros_entregados,
       r.estado_recepcion, r.clasificacion_leche,
       cc.acidez_dornic, cc.porcentaje_grasa, cc.porcentaje_proteina, cc.resultado_dictamen
FROM milk_reception r
INNER JOIN Farm f ON f.id_farm = r.farm_id_farm
                 AND f.producer_id_producer = r.farm_producer_id_producer
INNER JOIN usuario_externo u ON u.id_productor = f.producer_id_producer
                            AND u.usuario_mysql = SUBSTRING_INDEX(CURRENT_USER(), '@', 1)
LEFT JOIN controles_calidad cc ON cc.id_recepcion = r.id_reception;

CREATE OR REPLACE VIEW v_mis_liquidaciones AS
SELECT l.id_settlement AS id_liquidacion, l.start_date AS fecha_inicio, l.end_date AS fecha_fin,
       l.total_liters AS total_litros, l.total_amount_payable AS valor_total_pagar,
       l.payment_status AS estado_pago
FROM producer_settlement l
INNER JOIN usuario_externo u ON u.id_productor = l.producer_id_producer
                            AND u.usuario_mysql = SUBSTRING_INDEX(CURRENT_USER(), '@', 1);

CREATE OR REPLACE VIEW v_mis_pedidos AS
SELECT p.id_order AS id_pedido, p.order_date AS fecha_pedido, p.order_status AS estado_pedido, p.total
FROM customer_order p
INNER JOIN usuario_externo u ON u.id_cliente = p.customer_id_customer
                            AND u.usuario_mysql = SUBSTRING_INDEX(CURRENT_USER(), '@', 1);

CREATE OR REPLACE VIEW v_catalogo_productos AS
SELECT id_products AS id_productos, product_name AS nombre_producto,
       available_quantity_KG AS cantidad_disponible_KG
FROM processed_products
WHERE available_quantity_KG > 0;

-- El cliente solicita pedidos SOLO a su nombre (el id no se recibe por parametro)
-- CORRECCION: dentro de un procedimiento SQL SECURITY DEFINER, CURRENT_USER()
-- devuelve al DEFINER (root), no a quien lo invoca, y el cliente nunca se
-- encontraba. USER() devuelve la cuenta que abrio la conexion. (Las vistas
-- v_mis_* si pueden seguir usando CURRENT_USER(): en vistas devuelve al invocador.)
DROP PROCEDURE IF EXISTS sp_cliente_solicitar_pedido;
DELIMITER //
CREATE PROCEDURE sp_cliente_solicitar_pedido(IN p_total DECIMAL(14,2))
BEGIN
    DECLARE v_cliente INT DEFAULT NULL;
    SELECT id_cliente INTO v_cliente FROM usuario_externo
     WHERE usuario_mysql = SUBSTRING_INDEX(USER(), '@', 1);
    IF v_cliente IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Usuario no registrado como cliente';
    END IF;
    CALL sp_crear_pedido(v_cliente, p_total);
END //
DELIMITER ;

CREATE ROLE IF NOT EXISTS 'rol_productor_ganadero';
GRANT SELECT ON sucre_lacteo.v_mis_entregas      TO 'rol_productor_ganadero';
GRANT SELECT ON sucre_lacteo.v_mis_liquidaciones TO 'rol_productor_ganadero';

CREATE ROLE IF NOT EXISTS 'rol_cliente';
GRANT SELECT ON sucre_lacteo.v_mis_pedidos         TO 'rol_cliente';
GRANT SELECT ON sucre_lacteo.v_catalogo_productos  TO 'rol_cliente';
GRANT EXECUTE ON PROCEDURE sucre_lacteo.sp_cliente_solicitar_pedido TO 'rol_cliente';

CREATE USER IF NOT EXISTS 'usr_productor1'@'localhost' IDENTIFIED BY 'Prod_Sucre_2026!';
CREATE USER IF NOT EXISTS 'usr_cliente1'@'localhost'   IDENTIFIED BY 'Cli_Sucre_2026!';
GRANT 'rol_productor_ganadero' TO 'usr_productor1'@'localhost';
GRANT 'rol_cliente'            TO 'usr_cliente1'@'localhost';
SET DEFAULT ROLE ALL TO 'usr_productor1'@'localhost', 'usr_cliente1'@'localhost';

SHOW GRANTS FOR 'rol_productor_ganadero';
SHOW GRANTS FOR 'rol_cliente';
