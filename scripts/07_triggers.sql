-- ================================================================
-- SUCRE_LACTEO - TRIGGERS  [VERSION ESQUEMA EN]
-- Ejecutar DESPUES del DML (para que la carga de datos no los dispare)
-- ================================================================
USE sucre_lacteo;

-- ----------------------------------------------------------------
-- TRIGGER-A. Al marcar una recepcion como ACEPTADA, el tanque asignado
-- incrementa su contenido. Solo actua cuando el estado CAMBIA a ACEPTADA
-- (evita sumar dos veces si se vuelve a actualizar la fila).
-- ----------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_actualizar_contenido_tanque;
DELIMITER //
CREATE TRIGGER trg_actualizar_contenido_tanque
AFTER UPDATE ON milk_reception
FOR EACH ROW
BEGIN
    IF NEW.estado_recepcion = 'ACEPTADA'
       AND NOT (OLD.estado_recepcion <=> 'ACEPTADA') THEN
        UPDATE storage_tanks
           SET current_content_liters = current_content_liters + NEW.liters_delivered
         WHERE id_tank = NEW.storage_tanks_id_tank
           AND collection_center_id_center = NEW.storage_tanks_collection_center_id_center;
    END IF;
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- TRIGGER-B. Impide desbordar un tanque. Se ejecuta BEFORE UPDATE, antes
-- que el CHECK de la tabla, y cancela la sentencia con un mensaje claro.
-- Si lo dispara trg_actualizar_contenido_tanque, el UPDATE de la
-- recepcion tambien se cancela (la leche no cabe: no se acepta).
-- ----------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_prevenir_sobrecupo_tanque;
DELIMITER //
CREATE TRIGGER trg_prevenir_sobrecupo_tanque
BEFORE UPDATE ON storage_tanks
FOR EACH ROW
BEGIN
    IF NEW.current_content_liters > NEW.capacity_liters THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Operacion cancelada: el contenido supera la capacidad maxima del tanque';
    END IF;
    IF NEW.current_content_liters < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Operacion cancelada: el contenido del tanque no puede ser negativo';
    END IF;
END //
DELIMITER ;

-- ----------------------------------------------------------------
-- TRIGGER-C. Auditoria de cambios en los analisis quimicos.
-- La tabla de auditoria NO tiene FK hacia controles_calidad a proposito:
-- la evidencia de un cambio debe sobrevivir aunque se altere el control.
-- ----------------------------------------------------------------
CREATE TABLE IF NOT EXISTS auditoria_controles_calidad (
    id_auditoria       INT          NOT NULL AUTO_INCREMENT,
    id_control         INT          NOT NULL,
    fecha_modificacion DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    usuario_bd         VARCHAR(100) NOT NULL,
    acidez_anterior    DECIMAL(4,1) NULL,
    acidez_nueva       DECIMAL(4,1) NULL,
    dictamen_anterior  VARCHAR(10)  NULL,
    dictamen_nuevo     VARCHAR(10)  NULL,
    PRIMARY KEY (id_auditoria),
    KEY idx_auditoria_control (id_control)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS trg_auditar_cambios_calidad;
DELIMITER //
CREATE TRIGGER trg_auditar_cambios_calidad
AFTER UPDATE ON controles_calidad
FOR EACH ROW
BEGIN
    IF NOT (OLD.acidez_dornic        <=> NEW.acidez_dornic)
    OR NOT (OLD.resultado_dictamen   <=> NEW.resultado_dictamen)
    OR NOT (OLD.porcentaje_grasa     <=> NEW.porcentaje_grasa)
    OR NOT (OLD.porcentaje_proteina  <=> NEW.porcentaje_proteina)
    OR NOT (OLD.prueba_alcohol       <=> NEW.prueba_alcohol) THEN
        INSERT INTO auditoria_controles_calidad
            (id_control, usuario_bd, acidez_anterior, acidez_nueva, dictamen_anterior, dictamen_nuevo)
        VALUES
            (OLD.id_control, CURRENT_USER(), OLD.acidez_dornic, NEW.acidez_dornic,
             OLD.resultado_dictamen, NEW.resultado_dictamen);
    END IF;
END //
DELIMITER ;

-- ================================================================
-- TRIGGERS COMPLEMENTARIOS (reglas de negocio 4 y 8 del PDF)
-- ================================================================

-- Regla 4: una entrega que no esta ACEPTADA no puede avanzar a
-- transformacion. Ademas la entrega debe haber pasado por el tanque
-- desde el que se produce el lote.
DROP TRIGGER IF EXISTS trg_validar_entrega_para_lote;
DELIMITER //
CREATE TRIGGER trg_validar_entrega_para_lote
BEFORE INSERT ON lote_recepcion
FOR EACH ROW
BEGIN
    DECLARE v_estado VARCHAR(15) DEFAULT NULL;
    DECLARE v_tanque_recepcion INT DEFAULT NULL;
    DECLARE v_tanque_lote INT DEFAULT NULL;

    SELECT estado_recepcion, storage_tanks_id_tank
      INTO v_estado, v_tanque_recepcion
      FROM milk_reception WHERE id_reception = NEW.id_recepcion LIMIT 1;

    SELECT storage_tanks_id_tank
      INTO v_tanque_lote
      FROM production_batches WHERE id_batch = NEW.id_lote LIMIT 1;

    IF v_estado IS NULL OR v_estado <> 'ACEPTADA' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Una entrega no aceptada no puede avanzar a transformacion';
    END IF;
    IF v_tanque_lote IS NULL OR v_tanque_recepcion <> v_tanque_lote THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'La entrega no paso por el tanque de donde se produce el lote';
    END IF;
END //
DELIMITER ;

-- Regla 8: no se distribuye mas de lo disponible.
DROP TRIGGER IF EXISTS trg_validar_distribucion_disponible;
DELIMITER //
CREATE TRIGGER trg_validar_distribucion_disponible
BEFORE INSERT ON product_dispatches
FOR EACH ROW
BEGIN
    DECLARE v_disponible DECIMAL(10,2) DEFAULT NULL;

    SELECT available_quantity_KG INTO v_disponible
      FROM processed_products WHERE id_products = NEW.id_products LIMIT 1;

    IF v_disponible IS NULL OR NEW.quantity > v_disponible THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'No se puede distribuir una cantidad superior a la disponible';
    END IF;
END //
DELIMITER ;

-- Al despachar se descuenta del inventario disponible.
DROP TRIGGER IF EXISTS trg_descontar_inventario_despacho;
DELIMITER //
CREATE TRIGGER trg_descontar_inventario_despacho
AFTER INSERT ON product_dispatches
FOR EACH ROW
BEGIN
    UPDATE processed_products
       SET available_quantity_KG = available_quantity_KG - NEW.quantity
     WHERE id_products = NEW.id_products;
END //
DELIMITER ;

SHOW TRIGGERS;
