-- ================================================================
-- SUCRE_LACTEO - RETOS DDL (Modelo de Negocio 5)  [VERSION ESQUEMA EN]
-- Ejecutar DESPUES de SUCRELACTEO_EN.sql y ANTES de 03_DML.sql
--
-- Tablas del esquema actual usadas aqui:
--   milk_reception (antes recepciones_leche), production_batches
--   (antes lotes_produccion), Veterinarians (mydb).
-- Los objetos que EXIGE el enunciado conservan su nombre original
-- (controles_calidad, clasificacion_leche, estado_recepcion, etc.).
-- ================================================================
USE sucre_lacteo;

-- ----------------------------------------------------------------
-- AJUSTE 0. Correcciones minimas al esquema actual
-- ----------------------------------------------------------------
-- 0.1  Veterinarians.document y .Phone eran INT. Un celular colombiano
--      (3001234567) y muchas cedulas superan 2.147.483.647, por lo que el
--      INSERT falla (Out of range). Se pasan a VARCHAR conservando el UNIQUE.
ALTER TABLE mydb.Veterinarians
  MODIFY COLUMN `document` VARCHAR(20) NOT NULL,
  MODIFY COLUMN `Phone`    VARCHAR(20) NOT NULL;

-- 0.2  Las FK nuevas apuntan a id_reception / id_batch, que en el esquema
--      son SOLO la primera columna de una PK compuesta. InnoDB 8.0 lo acepta,
--      pero es una FK "no estandar" (MySQL 8.4 la rechaza por defecto).
--      Un indice UNICO sobre la columna autoincremental la vuelve estandar
--      y no cambia ningun dato.
ALTER TABLE milk_reception     ADD UNIQUE INDEX uq_milk_reception_id  (id_reception);
ALTER TABLE production_batches ADD UNIQUE INDEX uq_production_batches_id (id_batch);

-- ----------------------------------------------------------------
-- RETO A. Tabla controles_calidad
-- Laboratorio rapido de acidez y estabilidad proteica por cada
-- cantina / carro tanque que llega al centro de acopio.
-- La FK hacia milk_reception se configura en el reto C (con
-- ON DELETE RESTRICT / ON UPDATE CASCADE).
-- ----------------------------------------------------------------
CREATE TABLE controles_calidad (
  id_control          INT          NOT NULL AUTO_INCREMENT,
  id_recepcion        INT          NOT NULL,
  porcentaje_grasa    DECIMAL(4,2) NOT NULL,
  porcentaje_proteina DECIMAL(4,2) NOT NULL,
  acidez_dornic       DECIMAL(4,1) NOT NULL,
  prueba_alcohol      VARCHAR(10)  NOT NULL,
  resultado_dictamen  VARCHAR(10)  NOT NULL,
  fecha_control       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_control),
  CONSTRAINT chk_acidez_dornic      CHECK (acidez_dornic BETWEEN 10.0 AND 25.0),
  CONSTRAINT chk_prueba_alcohol     CHECK (prueba_alcohol IN ('APROBADO','RECHAZADO')),
  CONSTRAINT chk_resultado_dictamen CHECK (resultado_dictamen IN ('ACEPTADO','RECHAZADO')),
  CONSTRAINT chk_control_porcentajes CHECK (porcentaje_grasa > 0 AND porcentaje_proteina > 0)
) ENGINE=InnoDB;

-- ----------------------------------------------------------------
-- RETO B. Clasificacion de la leche cruda (ALTER TABLE)
-- NOTA: el enunciado pide DEFAULT 'TIPO_B', pero 'TIPO_B' no esta en la
-- lista permitida por el CHECK ('ESTANDAR_TIPO_B', ...). Con ese valor
-- cualquier INSERT sin clasificacion violaria el CHECK. Se usa
-- 'ESTANDAR_TIPO_B', que es el valor TIPO_B valido del dominio.
-- ----------------------------------------------------------------
ALTER TABLE milk_reception
  ADD COLUMN clasificacion_leche VARCHAR(30) NOT NULL DEFAULT 'ESTANDAR_TIPO_B',
  ADD CONSTRAINT chk_clasificacion_leche CHECK (
    clasificacion_leche IN ('EXCELENTE_TIPO_A','ESTANDAR_TIPO_B','INDUSTRIAL_TIPO_C','RECHAZADA'));

-- ----------------------------------------------------------------
-- RETO C. Integridad referencial + indice B-Tree
-- Primero el indice: la FK reutiliza su prefijo (id_recepcion) y MySQL
-- no crea un indice adicional redundante.
--
-- Justificacion del impacto en auditorias sanitarias:
--  * Ante un lote contaminado se parte de una recepcion y se pregunta
--    por su dictamen (WHERE id_recepcion = ? [AND resultado_dictamen = ?]).
--    Con el B-Tree compuesto la busqueda es O(log n) en lugar de un
--    recorrido completo de controles_calidad.
--  * Consultas como "recepciones con dictamen RECHAZADO" o los
--    NOT EXISTS / EXISTS por recepcion se resuelven solo con el indice
--    (cobertura), sin leer la tabla.
--  * El indice sirve ademas de soporte a la FK (el prefijo id_recepcion).
--  * Costo: un pequeno sobrecosto en INSERT/UPDATE, aceptable porque los
--    controles son pocos por recepcion y se consultan muchas mas veces
--    de las que se escriben.
--  * Limitacion: filtrar solo por resultado_dictamen NO usa el indice
--    (columna no inicial).
-- ----------------------------------------------------------------
CREATE INDEX idx_controles_recepcion_dictamen
  ON controles_calidad (id_recepcion, resultado_dictamen) USING BTREE;

-- RESTRICT: impide borrar una recepcion que ya tiene control (trazabilidad).
-- CASCADE : si cambia el id_reception, el control lo sigue.
ALTER TABLE controles_calidad
  ADD CONSTRAINT fk_controles_recepciones
  FOREIGN KEY (id_recepcion) REFERENCES milk_reception (id_reception)
  ON DELETE RESTRICT
  ON UPDATE CASCADE;

-- ================================================================
-- ESTRUCTURAS COMPLEMENTARIAS (necesarias para el resto de retos y
-- para las reglas de negocio del PDF)
-- ================================================================

-- estado de la recepcion: lo usan sp_registrar_control_calidad,
-- sp_procesar_acopio_integral, trg_actualizar_contenido_tanque y la
-- vista de KPI (regla 4: una entrega no conforme no avanza).
ALTER TABLE milk_reception
  ADD COLUMN estado_recepcion VARCHAR(15) NOT NULL DEFAULT 'PENDIENTE',
  ADD CONSTRAINT chk_estado_recepcion CHECK (estado_recepcion IN ('PENDIENTE','ACEPTADA','RECHAZADA'));

-- las vistas "de hoy" y los reportes por mes filtran por fecha
CREATE INDEX idx_recepciones_fecha ON milk_reception (reception_date);

-- Regla 5: un lote integra varias entregas (y una entrega puede alimentar
-- varios lotes). Sin esta tabla la trazabilidad finca -> lote solo seria
-- posible por tanque, que mezcla leche de muchas entregas.
-- id_lote  -> production_batches.id_batch
-- id_recepcion -> milk_reception.id_reception
CREATE TABLE lote_recepcion (
  id_lote       INT           NOT NULL,
  id_recepcion  INT           NOT NULL,
  litros_usados DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (id_lote, id_recepcion),
  KEY idx_lote_recepcion_recepcion (id_recepcion),
  CONSTRAINT chk_lote_recepcion_litros CHECK (litros_usados > 0),
  CONSTRAINT fk_lote_recepcion_lote
    FOREIGN KEY (id_lote) REFERENCES production_batches (id_batch)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_lote_recepcion_recepcion
    FOREIGN KEY (id_recepcion) REFERENCES milk_reception (id_reception)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Verificacion
SHOW CREATE TABLE controles_calidad;
SHOW INDEX FROM controles_calidad;
