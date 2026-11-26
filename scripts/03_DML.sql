-- ================================================================
-- SUCRE_LACTEO - SCRIPT DML (datos de prueba + consultas del PDF)
-- VERSION ESQUEMA EN (SUCRELACTEO_EN.sql)
-- Ejecutar DESPUES de SUCRELACTEO_EN.sql y 02_DDL_RETOS.sql.
-- Ejecutar ANTES de views / functions / procedures / triggers / DCL
-- (asi los INSERT no disparan triggers ni validaciones de procedimientos).
-- Compatible con MySQL 8.0+ (CTE y funciones de ventana).
-- No crea ni modifica estructuras.
--
-- Diseno de los datos (necesario para que los retos devuelvan filas):
--  * 16 fincas / 10 productores: 6 productores tienen 2 fincas (regla 1).
--  * 6 municipios con 2 fincas (Sincelejo, Corozal, Sampues, San Marcos,
--    Majagual, San Benito Abad): permite el reto de subconsulta
--    correlacionada por municipio.
--  * Rutas 'San Jorge' y 'Sabana' (reto JOIN-B) y una ruta 'Mojana'.
--  * 72 recepciones: sep-oct 2026 (con control de calidad), 4 del
--    03-nov sin control y 4 de HOY sin control (vista de pendientes).
--  * 3 recepciones RECHAZADAS (2 por acidez > 18 Dornic, 1 por prueba
--    de alcohol): produce zonas ALERTA y CRITICA en la vista de KPI.
--
-- Cambios frente a la version anterior (esquema en espanol):
--  * Tablas/columnas renombradas al esquema en ingles.
--  * El vehiculo ya NO pertenece a la ruta: se registra en cada recepcion
--    (milk_reception.vehicle_license_plate).
--  * Valores de columnas con DEFAULT en ingles ('ACTIVE', 'PENDING',
--    'PAID', 'DELIVERED', 'FINISHED'...). Los valores que exige el PDF
--    (ACEPTADA, RECHAZADA, EXCELENTE_TIPO_A, ...) se mantienen.
--  * Datos nuevos para las tablas agregadas: Veterinarians, Field_Report,
--    mastitis_details, supplement, Supplement_history, Cows, Paddock.
-- ================================================================
USE sucre_lacteo;

-- ------------------------------------------------
-- 1. INSERT
-- ------------------------------------------------
START TRANSACTION;

INSERT INTO address (id_address,country,department,city,postal_code) VALUES
(1,'Colombia','Sucre','Sincelejo','700001'),(2,'Colombia','Sucre','Corozal','705030'),
(3,'Colombia','Sucre','Sampues','705040'),(4,'Colombia','Sucre','Los Palmitos','705050'),
(5,'Colombia','Sucre','Morroa','705070'),(6,'Colombia','Sucre','San Marcos','703030'),
(7,'Colombia','Sucre','Covenas','706050'),(8,'Colombia','Sucre','Toluviejo','706010'),
(9,'Colombia','Cordoba','Monteria','230001'),(10,'Colombia','Bolivar','Cartagena','130001');

INSERT INTO producer (id_producer,name,document,phone,address) VALUES
(1,'Carlos Martinez','100100001','3001000001','Vereda El Naranjo'),
(2,'Maria Rodriguez','100100002','3001000002','Vereda Las Flores'),
(3,'Jose Perez','100100003','3001000003','Sector La Esperanza'),
(4,'Ana Gomez','100100004','3001000004','Vereda El Carmen'),
(5,'Luis Hernandez','100100005','3001000005','Finca La Union'),
(6,'Rosa Diaz','100100006','3001000006','Vereda San Miguel'),
(7,'Pedro Torres','100100007','3001000007','Sector El Prado'),
(8,'Luz Ramirez','100100008','3001000008','Vereda Palmira'),
(9,'Miguel Castro','100100009','3001000009','Finca El Recuerdo'),
(10,'Sofia Jimenez','100100010','3001000010','Vereda El Bongo');

INSERT INTO customer (id_customer,name,cell,identification,address_id_address) VALUES
(1,'Comercializadora La Costa','3012000001','900100001',1),
(2,'Tienda El Campo','3012000002','900100002',2),
(3,'Supermercado Sucre','3012000003','900100003',3),
(4,'Distribuciones del Norte','3012000004','900100004',4),
(5,'Minimercado Central','3012000005','900100005',5),
(6,'Alimentos Caribe','3012000006','900100006',6),
(7,'Lacteos La Sabana','3012000007','900100007',7),
(8,'Tienda San Jose','3012000008','900100008',8),
(9,'Comercial El Prado','3012000009','900100009',9),
(10,'Mercado Familiar','3012000010','900100010',10);

INSERT INTO driver (id_driver,name,phone) VALUES
(1,'Andres Herrera','3023000001'),(2,'Jorge Alvarez','3023000002'),
(3,'Camilo Ortega','3023000003'),(4,'Daniel Mendoza','3023000004'),
(5,'Felipe Rios','3023000005');

INSERT INTO collection_center (id_center,center_name,status,address_id_address) VALUES
(1,'Centro Sincelejo','ACTIVE',1),(2,'Centro Corozal','ACTIVE',2),
(3,'Centro Sampues','ACTIVE',3),(4,'Centro Los Palmitos','ACTIVE',4),
(5,'Centro Morroa','ACTIVE',5);

INSERT INTO vehicle (license_plate,vehicle_type,capacity_liters) VALUES
('SLA101','Camion cisterna',8000),('SLA102','Camion cisterna',10000),
('SLA103','Camion refrigerado',6000),('SLA104','Camion cisterna',7500),
('SLA105','Camion refrigerado',9000);

-- Fincas: 16 (6 productores con dos fincas)
INSERT INTO Farm (id_farm,farm_name,municipality,rural_district,producer_id_producer) VALUES
(1,'Finca El Naranjo','Sincelejo','El Naranjo',1),
(2,'Finca Las Flores','Corozal','Las Flores',2),
(3,'Finca La Esperanza','Sampues','La Esperanza',3),
(4,'Finca El Carmen','Los Palmitos','El Carmen',4),
(5,'Finca La Union','Morroa','La Union',5),
(6,'Finca San Miguel','San Marcos','San Miguel',6),
(7,'Finca El Prado','Majagual','El Prado',7),
(8,'Finca Palmira','Guaranda','Palmira',8),
(9,'Finca El Recuerdo','San Benito Abad','El Recuerdo',9),
(10,'Finca El Bongo','Since','El Bongo',10),
(11,'Finca El Naranjal II','Sincelejo','Buenavista',1),
(12,'Finca Las Flores Norte','Corozal','Las Brisas',2),
(13,'Finca Santa Ana','Sampues','Santa Ana',3),
(14,'Finca San Miguel II','San Marcos','La Ceiba',6),
(15,'Finca La Mojana','Majagual','Mojana Alta',7),
(16,'Finca El Recreo','San Benito Abad','El Recreo',9);

INSERT INTO storage_tanks (id_tank,capacity_liters,current_content_liters,collection_center_id_center) VALUES
(1,10000,2500,1),(2,10000,3200,1),(3,9000,4100,2),(4,9000,2800,2),
(5,8000,3500,3),(6,8000,2200,3),(7,10000,5000,4),(8,10000,3900,4),
(9,7500,1800,5),(10,7500,2700,5);

-- Rutas: dos 'San Jorge', dos 'Sabana' y una 'Mojana' (reto JOIN-B filtra San Jorge y Sabana)
INSERT INTO collection_route (id_route,route_name,driver_id_driver,collection_center_id_center,collection_center_address_id_address) VALUES
(1,'Ruta Sabana',1,1,1),(2,'Ruta San Jorge',2,2,2),(3,'Ruta Mojana',3,3,3),
(4,'Ruta Sabana Norte',4,4,4),(5,'Ruta San Jorge Sur',5,5,5);

-- Recepciones: 72 (ids 1-64 con control; 65-68 del 03-nov sin control; 69-72 de HOY sin control)
INSERT INTO milk_reception (id_reception,reception_date,liters_delivered,temperature,farm_id_farm,farm_producer_id_producer,collection_route_id_route,collection_route_driver_id_driver,vehicle_license_plate,storage_tanks_id_tank,storage_tanks_collection_center_id_center,estado_recepcion,clasificacion_leche) VALUES
(1,'2026-09-10 06:20:00',470,4.5,1,1,1,1,'SLA101',1,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(2,'2026-09-10 06:40:00',550,4.3,2,2,2,2,'SLA102',3,2,'ACEPTADA','INDUSTRIAL_TIPO_C'),
(3,'2026-09-10 07:00:00',370,4.4,3,3,3,3,'SLA103',5,3,'ACEPTADA','ESTANDAR_TIPO_B'),
(4,'2026-09-10 07:20:00',590,4.1,4,4,4,4,'SLA104',7,4,'ACEPTADA','INDUSTRIAL_TIPO_C'),
(5,'2026-09-10 07:40:00',450,4.4,5,5,5,5,'SLA105',9,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(6,'2026-09-10 06:00:00',460,3.8,6,6,1,1,'SLA101',1,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(7,'2026-09-10 06:20:00',560,4.1,7,7,2,2,'SLA102',3,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(8,'2026-09-10 06:40:00',410,3.9,8,8,3,3,'SLA103',5,3,'ACEPTADA','EXCELENTE_TIPO_A'),
(9,'2026-09-10 07:00:00',620,3.8,9,9,4,4,'SLA104',7,4,'ACEPTADA','ESTANDAR_TIPO_B'),
(10,'2026-09-10 07:20:00',480,4.5,10,10,5,5,'SLA105',9,5,'ACEPTADA','EXCELENTE_TIPO_A'),
(11,'2026-09-10 07:40:00',350,4.2,11,1,1,1,'SLA101',1,1,'ACEPTADA','ESTANDAR_TIPO_B'),
(12,'2026-09-10 06:00:00',500,3.8,12,2,2,2,'SLA102',3,2,'ACEPTADA','EXCELENTE_TIPO_A'),
(13,'2026-09-10 06:20:00',430,3.8,13,3,3,3,'SLA103',5,3,'ACEPTADA','EXCELENTE_TIPO_A'),
(14,'2026-09-10 06:40:00',550,4.0,14,6,4,4,'SLA104',7,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(15,'2026-09-10 07:00:00',430,4.2,15,7,5,5,'SLA105',9,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(16,'2026-09-10 07:20:00',500,4.2,16,9,1,1,'SLA101',1,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(17,'2026-09-24 06:20:00',440,3.9,1,1,1,1,'SLA101',2,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(18,'2026-09-24 06:40:00',520,4.1,2,2,2,2,'SLA102',4,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(19,'2026-09-24 07:00:00',370,4.2,3,3,3,3,'SLA103',6,3,'RECHAZADA','RECHAZADA'),
(20,'2026-09-24 07:20:00',610,4.1,4,4,4,4,'SLA104',8,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(21,'2026-09-24 07:40:00',510,4.3,5,5,5,5,'SLA105',10,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(22,'2026-09-24 06:00:00',500,4.2,6,6,1,1,'SLA101',2,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(23,'2026-09-24 06:20:00',570,4.1,7,7,2,2,'SLA102',4,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(24,'2026-09-24 06:40:00',410,4.4,8,8,3,3,'SLA103',6,3,'ACEPTADA','ESTANDAR_TIPO_B'),
(25,'2026-09-24 07:00:00',590,3.9,9,9,4,4,'SLA104',8,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(26,'2026-09-24 07:20:00',510,4.2,10,10,5,5,'SLA105',10,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(27,'2026-09-24 07:40:00',400,4.3,11,1,1,1,'SLA101',2,1,'ACEPTADA','ESTANDAR_TIPO_B'),
(28,'2026-09-24 06:00:00',480,4.2,12,2,2,2,'SLA102',4,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(29,'2026-09-24 06:20:00',410,3.9,13,3,3,3,'SLA103',6,3,'ACEPTADA','ESTANDAR_TIPO_B'),
(30,'2026-09-24 06:40:00',590,3.9,14,6,4,4,'SLA104',8,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(31,'2026-09-24 07:00:00',460,3.9,15,7,5,5,'SLA105',10,5,'ACEPTADA','INDUSTRIAL_TIPO_C'),
(32,'2026-09-24 07:20:00',530,4.1,16,9,1,1,'SLA101',2,1,'ACEPTADA','INDUSTRIAL_TIPO_C'),
(33,'2026-10-02 06:20:00',430,4.3,1,1,1,1,'SLA101',1,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(34,'2026-10-02 06:40:00',540,4.0,2,2,2,2,'SLA102',3,2,'ACEPTADA','EXCELENTE_TIPO_A'),
(35,'2026-10-02 07:00:00',410,4.2,3,3,3,3,'SLA103',5,3,'ACEPTADA','ESTANDAR_TIPO_B'),
(36,'2026-10-02 07:20:00',650,3.8,4,4,4,4,'SLA104',7,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(37,'2026-10-02 07:40:00',460,4.5,5,5,5,5,'SLA105',9,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(38,'2026-10-02 06:00:00',500,4.3,6,6,1,1,'SLA101',1,1,'ACEPTADA','ESTANDAR_TIPO_B'),
(39,'2026-10-02 06:20:00',510,3.8,7,7,2,2,'SLA102',3,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(40,'2026-10-02 06:40:00',420,4.3,8,8,3,3,'SLA103',5,3,'ACEPTADA','EXCELENTE_TIPO_A'),
(41,'2026-10-02 07:00:00',630,4.0,9,9,4,4,'SLA104',7,4,'ACEPTADA','INDUSTRIAL_TIPO_C'),
(42,'2026-10-02 07:20:00',530,4.4,10,10,5,5,'SLA105',9,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(43,'2026-10-02 07:40:00',400,3.8,11,1,1,1,'SLA101',1,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(44,'2026-10-02 06:00:00',510,4.0,12,2,2,2,'SLA102',3,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(45,'2026-10-02 06:20:00',410,4.1,13,3,3,3,'SLA103',5,3,'RECHAZADA','RECHAZADA'),
(46,'2026-10-02 06:40:00',560,4.3,14,6,4,4,'SLA104',7,4,'ACEPTADA','ESTANDAR_TIPO_B'),
(47,'2026-10-02 07:00:00',430,4.3,15,7,5,5,'SLA105',9,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(48,'2026-10-02 07:20:00',520,4.1,16,9,1,1,'SLA101',1,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(49,'2026-10-09 06:20:00',490,3.9,1,1,1,1,'SLA101',2,1,'ACEPTADA','ESTANDAR_TIPO_B'),
(50,'2026-10-09 06:40:00',560,4.1,2,2,2,2,'SLA102',4,2,'ACEPTADA','ESTANDAR_TIPO_B'),
(51,'2026-10-09 07:00:00',400,4.4,3,3,3,3,'SLA103',6,3,'ACEPTADA','ESTANDAR_TIPO_B'),
(52,'2026-10-09 07:20:00',640,4.4,4,4,4,4,'SLA104',8,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(53,'2026-10-09 07:40:00',490,4.3,5,5,5,5,'SLA105',10,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(54,'2026-10-09 06:00:00',480,4.3,6,6,1,1,'SLA101',2,1,'ACEPTADA','EXCELENTE_TIPO_A'),
(55,'2026-10-09 06:20:00',560,4.5,7,7,2,2,'SLA102',4,2,'ACEPTADA','EXCELENTE_TIPO_A'),
(56,'2026-10-09 06:40:00',400,3.9,8,8,3,3,'SLA103',6,3,'ACEPTADA','INDUSTRIAL_TIPO_C'),
(57,'2026-10-09 07:00:00',580,4.0,9,9,4,4,'SLA104',8,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(58,'2026-10-09 07:20:00',500,3.8,10,10,5,5,'SLA105',10,5,'ACEPTADA','EXCELENTE_TIPO_A'),
(59,'2026-10-09 07:40:00',370,4.0,11,1,1,1,'SLA101',2,1,'RECHAZADA','RECHAZADA'),
(60,'2026-10-09 06:00:00',440,3.9,12,2,2,2,'SLA102',4,2,'ACEPTADA','EXCELENTE_TIPO_A'),
(61,'2026-10-09 06:20:00',450,4.2,13,3,3,3,'SLA103',6,3,'ACEPTADA','ESTANDAR_TIPO_B'),
(62,'2026-10-09 06:40:00',580,4.5,14,6,4,4,'SLA104',8,4,'ACEPTADA','EXCELENTE_TIPO_A'),
(63,'2026-10-09 07:00:00',410,4.1,15,7,5,5,'SLA105',10,5,'ACEPTADA','ESTANDAR_TIPO_B'),
(64,'2026-10-09 07:20:00',520,4.1,16,9,1,1,'SLA101',2,1,'ACEPTADA','ESTANDAR_TIPO_B'),
(65,'2026-11-03 06:30:00',450,4.0,1,1,1,1,'SLA101',1,1,'PENDIENTE','ESTANDAR_TIPO_B'),
(66,'2026-11-03 06:30:00',610,4.0,4,4,4,4,'SLA104',7,4,'PENDIENTE','ESTANDAR_TIPO_B'),
(67,'2026-11-03 06:30:00',530,4.0,7,7,2,2,'SLA102',3,2,'PENDIENTE','ESTANDAR_TIPO_B'),
(68,'2026-11-03 06:30:00',470,4.0,12,2,2,2,'SLA102',3,2,'PENDIENTE','ESTANDAR_TIPO_B'),
(69,TIMESTAMP(CURDATE(), '06:10:00'),520,4.1,2,2,2,2,'SLA102',4,2,'PENDIENTE','ESTANDAR_TIPO_B'),
(70,TIMESTAMP(CURDATE(), '06:30:00'),480,4.1,5,5,5,5,'SLA105',10,5,'PENDIENTE','ESTANDAR_TIPO_B'),
(71,TIMESTAMP(CURDATE(), '06:50:00'),410,4.1,8,8,3,3,'SLA103',6,3,'PENDIENTE','ESTANDAR_TIPO_B'),
(72,TIMESTAMP(CURDATE(), '07:10:00'),500,4.1,10,10,5,5,'SLA105',10,5,'PENDIENTE','ESTANDAR_TIPO_B');

-- Controles de calidad: 64 (uno por cada recepcion historica)
INSERT INTO controles_calidad (id_control,id_recepcion,porcentaje_grasa,porcentaje_proteina,acidez_dornic,prueba_alcohol,resultado_dictamen,fecha_control) VALUES
(1,1,3.69,3.20,15.6,'APROBADO','ACEPTADO','2026-09-10 07:50:00'),
(2,2,3.10,2.99,13.3,'APROBADO','ACEPTADO','2026-09-10 08:10:00'),
(3,3,3.78,3.05,14.7,'APROBADO','ACEPTADO','2026-09-10 08:30:00'),
(4,4,3.05,3.09,13.6,'APROBADO','ACEPTADO','2026-09-10 08:50:00'),
(5,5,3.36,3.10,16.2,'APROBADO','ACEPTADO','2026-09-10 09:10:00'),
(6,6,3.81,3.48,15.5,'APROBADO','ACEPTADO','2026-09-10 07:30:00'),
(7,7,3.68,3.06,16.2,'APROBADO','ACEPTADO','2026-09-10 07:50:00'),
(8,8,4.08,3.24,15.9,'APROBADO','ACEPTADO','2026-09-10 08:10:00'),
(9,9,3.42,3.37,15.3,'APROBADO','ACEPTADO','2026-09-10 08:30:00'),
(10,10,3.68,3.35,16.6,'APROBADO','ACEPTADO','2026-09-10 08:50:00'),
(11,11,3.46,3.48,15.9,'APROBADO','ACEPTADO','2026-09-10 09:10:00'),
(12,12,3.85,3.46,15.5,'APROBADO','ACEPTADO','2026-09-10 07:30:00'),
(13,13,3.54,3.32,16.7,'APROBADO','ACEPTADO','2026-09-10 07:50:00'),
(14,14,3.98,3.26,14.7,'APROBADO','ACEPTADO','2026-09-10 08:10:00'),
(15,15,3.58,3.11,17.1,'APROBADO','ACEPTADO','2026-09-10 08:30:00'),
(16,16,3.70,3.32,16.0,'APROBADO','ACEPTADO','2026-09-10 08:50:00'),
(17,17,3.93,3.38,16.2,'APROBADO','ACEPTADO','2026-09-24 07:50:00'),
(18,18,3.49,3.20,15.0,'APROBADO','ACEPTADO','2026-09-24 08:10:00'),
(19,19,3.32,3.15,20.0,'APROBADO','RECHAZADO','2026-09-24 08:30:00'),
(20,20,4.09,3.40,16.6,'APROBADO','ACEPTADO','2026-09-24 08:50:00'),
(21,21,3.45,3.30,15.8,'APROBADO','ACEPTADO','2026-09-24 09:10:00'),
(22,22,3.95,3.36,15.4,'APROBADO','ACEPTADO','2026-09-24 07:30:00'),
(23,23,4.08,3.04,15.4,'APROBADO','ACEPTADO','2026-09-24 07:50:00'),
(24,24,3.68,3.17,14.7,'APROBADO','ACEPTADO','2026-09-24 08:10:00'),
(25,25,4.09,3.31,15.8,'APROBADO','ACEPTADO','2026-09-24 08:30:00'),
(26,26,4.03,3.17,14.4,'APROBADO','ACEPTADO','2026-09-24 08:50:00'),
(27,27,3.97,3.06,16.3,'APROBADO','ACEPTADO','2026-09-24 09:10:00'),
(28,28,3.87,3.10,15.6,'APROBADO','ACEPTADO','2026-09-24 07:30:00'),
(29,29,3.65,3.32,17.1,'APROBADO','ACEPTADO','2026-09-24 07:50:00'),
(30,30,4.06,3.36,14.7,'APROBADO','ACEPTADO','2026-09-24 08:10:00'),
(31,31,3.07,2.92,13.5,'APROBADO','ACEPTADO','2026-09-24 08:30:00'),
(32,32,3.10,2.91,13.3,'APROBADO','ACEPTADO','2026-09-24 08:50:00'),
(33,33,3.67,3.33,16.2,'APROBADO','ACEPTADO','2026-10-02 07:50:00'),
(34,34,3.78,3.24,16.2,'APROBADO','ACEPTADO','2026-10-02 08:10:00'),
(35,35,3.42,3.27,17.2,'APROBADO','ACEPTADO','2026-10-02 08:30:00'),
(36,36,3.94,3.36,14.5,'APROBADO','ACEPTADO','2026-10-02 08:50:00'),
(37,37,3.90,3.07,14.7,'APROBADO','ACEPTADO','2026-10-02 09:10:00'),
(38,38,3.46,3.44,17.4,'APROBADO','ACEPTADO','2026-10-02 07:30:00'),
(39,39,3.47,3.25,14.5,'APROBADO','ACEPTADO','2026-10-02 07:50:00'),
(40,40,3.56,3.27,16.7,'APROBADO','ACEPTADO','2026-10-02 08:10:00'),
(41,41,3.01,3.05,13.8,'APROBADO','ACEPTADO','2026-10-02 08:30:00'),
(42,42,3.83,3.41,17.1,'APROBADO','ACEPTADO','2026-10-02 08:50:00'),
(43,43,3.96,3.44,16.0,'APROBADO','ACEPTADO','2026-10-02 09:10:00'),
(44,44,3.42,3.26,14.8,'APROBADO','ACEPTADO','2026-10-02 07:30:00'),
(45,45,3.67,3.18,16.9,'RECHAZADO','RECHAZADO','2026-10-02 07:50:00'),
(46,46,3.42,3.07,16.7,'APROBADO','ACEPTADO','2026-10-02 08:10:00'),
(47,47,3.40,3.03,16.3,'APROBADO','ACEPTADO','2026-10-02 08:30:00'),
(48,48,3.72,3.24,16.4,'APROBADO','ACEPTADO','2026-10-02 08:50:00'),
(49,49,4.01,3.03,16.7,'APROBADO','ACEPTADO','2026-10-09 07:50:00'),
(50,50,3.33,3.05,15.0,'APROBADO','ACEPTADO','2026-10-09 08:10:00'),
(51,51,3.32,3.45,15.8,'APROBADO','ACEPTADO','2026-10-09 08:30:00'),
(52,52,3.56,3.49,14.6,'APROBADO','ACEPTADO','2026-10-09 08:50:00'),
(53,53,3.46,3.14,16.2,'APROBADO','ACEPTADO','2026-10-09 09:10:00'),
(54,54,3.95,3.25,15.9,'APROBADO','ACEPTADO','2026-10-09 07:30:00'),
(55,55,3.72,3.44,15.1,'APROBADO','ACEPTADO','2026-10-09 07:50:00'),
(56,56,3.09,3.08,13.8,'APROBADO','ACEPTADO','2026-10-09 08:10:00'),
(57,57,3.66,3.21,15.0,'APROBADO','ACEPTADO','2026-10-09 08:30:00'),
(58,58,3.55,3.34,15.6,'APROBADO','ACEPTADO','2026-10-09 08:50:00'),
(59,59,3.33,3.09,19.4,'APROBADO','RECHAZADO','2026-10-09 09:10:00'),
(60,60,3.92,3.47,14.8,'APROBADO','ACEPTADO','2026-10-09 07:30:00'),
(61,61,3.59,3.13,16.3,'APROBADO','ACEPTADO','2026-10-09 07:50:00'),
(62,62,3.67,3.37,14.8,'APROBADO','ACEPTADO','2026-10-09 08:10:00'),
(63,63,4.01,3.08,14.7,'APROBADO','ACEPTADO','2026-10-09 08:30:00'),
(64,64,3.48,3.35,16.4,'APROBADO','ACEPTADO','2026-10-09 08:50:00');

INSERT INTO milk_price (id_price,classification,price_per_liter,validity_start_date,validity_end_date) VALUES
(1,'EXCELENTE_TIPO_A',2200,'2026-01-01',NULL),
(3,'INDUSTRIAL_TIPO_C',1800,'2026-01-01',NULL),
(5,'ESTANDAR_TIPO_B',1900,'2026-01-01',NULL);

-- Los precios usan EXACTAMENTE los mismos valores que recepciones_leche.clasificacion_leche,
-- de modo que la liquidacion se puede calcular con un JOIN por clasificacion.
-- Liquidaciones 01-15 oct (solo leche ACEPTADA)
INSERT INTO producer_settlement (id_settlement,start_date,end_date,total_liters,total_amount_payable,payment_status,producer_id_producer) VALUES
(1,'2026-10-01','2026-10-15',1320,2757000,'PENDING',1),
(2,'2026-10-01','2026-10-15',2050,4189000,'PENDING',2),
(3,'2026-10-01','2026-10-15',1260,2394000,'PAID',3),
(4,'2026-10-01','2026-10-15',1290,2838000,'PENDING',4),
(5,'2026-10-01','2026-10-15',950,1805000,'PAID',5),
(6,'2026-10-01','2026-10-15',2120,4346000,'PENDING',6),
(7,'2026-10-01','2026-10-15',1910,3797000,'PENDING',7),
(8,'2026-10-01','2026-10-15',820,1644000,'PAID',8),
(9,'2026-10-01','2026-10-15',2250,4542000,'PENDING',9),
(10,'2026-10-01','2026-10-15',1030,2107000,'PENDING',10);

INSERT INTO settlement_details (id_settlement_details,liters,applied_price,sub_total,milk_price_id_price,milk_reception_id_reception,milk_reception_farm_id_farm,milk_reception_farm_producer_id_producer,producer_settlement_id_settlement,producer_settlement_producer_id_producer) VALUES
(1,430,2200,946000,1,33,1,1,1,1),
(2,400,2200,880000,1,43,11,1,1,1),
(3,490,1900,931000,5,49,1,1,1,1),
(4,540,2200,1188000,1,34,2,2,2,2),
(5,510,1900,969000,5,44,12,2,2,2),
(6,560,1900,1064000,5,50,2,2,2,2),
(7,440,2200,968000,1,60,12,2,2,2),
(8,410,1900,779000,5,35,3,3,3,3),
(9,400,1900,760000,5,51,3,3,3,3),
(10,450,1900,855000,5,61,13,3,3,3),
(11,650,2200,1430000,1,36,4,4,4,4),
(12,640,2200,1408000,1,52,4,4,4,4),
(13,460,1900,874000,5,37,5,5,5,5),
(14,490,1900,931000,5,53,5,5,5,5),
(15,500,1900,950000,5,38,6,6,6,6),
(16,560,1900,1064000,5,46,14,6,6,6),
(17,480,2200,1056000,1,54,6,6,6,6),
(18,580,2200,1276000,1,62,14,6,6,6),
(19,510,1900,969000,5,39,7,7,7,7),
(20,430,1900,817000,5,47,15,7,7,7),
(21,560,2200,1232000,1,55,7,7,7,7),
(22,410,1900,779000,5,63,15,7,7,7),
(23,420,2200,924000,1,40,8,8,8,8),
(24,400,1800,720000,3,56,8,8,8,8),
(25,630,1800,1134000,3,41,9,9,9,9),
(26,520,2200,1144000,1,48,16,9,9,9),
(27,580,2200,1276000,1,57,9,9,9,9),
(28,520,1900,988000,5,64,16,9,9,9),
(29,530,1900,1007000,5,42,10,10,10,10),
(30,500,2200,1100000,1,58,10,10,10,10);

-- Lotes y productos (cada lote usa su tanque; 5 centros con al menos un queso)
INSERT INTO production_batches (id_batch,production_date,product_type,`yield`,batch_status,storage_tanks_id_tank,storage_tanks_collection_center_id_center) VALUES
(1,'2026-10-10','Queso costeño',10.5,'FINISHED',1,1),(2,'2026-10-10','Queso costeño',10.2,'FINISHED',3,2),
(3,'2026-10-11','Queso doble crema',11.0,'FINISHED',5,3),(4,'2026-10-11','Queso doble crema',10.8,'FINISHED',7,4),
(5,'2026-10-12','Arequipe',7.5,'FINISHED',9,5),(6,'2026-10-12','Queso costeño',10.4,'FINISHED',2,1),
(7,'2026-10-13','Yogur de fresa',8.7,'FINISHED',4,2),(8,'2026-10-13','Suero costeño',9.4,'FINISHED',6,3),
(9,'2026-10-14','Queso doble crema',10.6,'FINISHED',8,4),(10,'2026-10-14','Queso costeño',10.9,'FINISHED',10,5);

INSERT INTO processed_products (id_products,product_name,produced_quantity_KG,available_quantity_KG,production_batches_id_batch,production_batches_storage_tanks_id_tank,production_batches_storage_tanks_collection_center_id_center) VALUES
(1,'Queso costeño 500 g',500,420,1,1,1),(2,'Queso costeño 250 g',400,350,2,3,2),
(3,'Queso doble crema 500 g',350,300,3,5,3),(4,'Queso doble crema 1 kg',600,510,4,7,4),
(5,'Arequipe 250 g',250,200,5,9,5),(6,'Queso costeño 1 kg',480,400,6,2,1),
(7,'Yogur fresa 1 L',420,370,7,4,2),(8,'Suero costeño 1 kg',380,320,8,6,3),
(9,'Queso doble crema 750 g',550,470,9,8,4),(10,'Queso costeño 1 kg Premium',300,240,10,10,5);

-- Regla 5: que entregas (aceptadas) alimentaron cada lote
INSERT INTO lote_recepcion (id_lote,id_recepcion,litros_usados) VALUES
(1,48,520),
(1,43,400),
(1,38,500),
(2,44,510),
(2,39,510),
(2,34,540),
(3,40,420),
(3,35,410),
(3,13,430),
(4,46,560),
(4,41,630),
(4,36,650),
(5,47,430),
(5,42,530),
(5,37,460),
(6,64,520),
(6,54,480),
(6,49,490),
(7,60,440),
(7,55,560),
(7,50,560),
(8,61,450),
(8,56,400),
(8,51,400),
(9,62,580),
(9,57,580),
(9,52,640),
(10,63,410),
(10,58,500),
(10,53,490);

-- Pedidos y distribucion (despues de la produccion de los lotes)
INSERT INTO customer_order (id_order,order_date,order_status,total,customer_id_customer) VALUES
(1,'2026-10-17 08:00:00','DELIVERED',180000,1),(2,'2026-10-17 08:30:00','PENDING',240000,2),
(3,'2026-10-17 09:00:00','PAID',150000,3),(4,'2026-10-17 09:30:00','DELIVERED',320000,4),
(5,'2026-10-17 10:00:00','PENDING',125000,5),(6,'2026-10-18 08:00:00','PAID',210000,6),
(7,'2026-10-18 08:30:00','DELIVERED',275000,7),(8,'2026-10-18 09:00:00','PENDING',190000,8),
(9,'2026-10-18 09:30:00','PAID',340000,9),(10,'2026-10-18 10:00:00','DELIVERED',160000,10);

INSERT INTO dispatches (id_dispatches,destination,dispatch_date) VALUES
(1,'Sincelejo - Zona centro','2026-10-17 11:00:00'),(2,'Corozal - Zona comercial','2026-10-17 11:30:00'),
(3,'Sampues - Mercado','2026-10-17 12:00:00'),(4,'Los Palmitos - Centro','2026-10-17 12:30:00'),
(5,'Morroa - Zona urbana','2026-10-17 13:00:00'),(6,'San Marcos - Mercado','2026-10-18 11:00:00'),
(7,'Covenas - Zona hotelera','2026-10-18 11:30:00'),(8,'Toluviejo - Centro','2026-10-18 12:00:00'),
(9,'Monteria - Distribuidor','2026-10-18 12:30:00'),(10,'Cartagena - Distribuidor','2026-10-18 13:00:00');

INSERT INTO order_detail (id_OrderDetails,requested_quantity,unit_price,processed_products_id_products,customer_order_id_order,customer_order_customer_id_customer,dispatches_id_dispatches) VALUES
(1,20,9000,1,1,1,1),(2,30,8000,2,2,2,2),(3,15,10000,3,3,3,3),
(4,25,12800,4,4,4,4),(5,10,12500,5,5,5,5),(6,20,10500,6,6,6,6),
(7,25,11000,7,7,7,7),(8,15,9500,8,8,8,8),(9,20,17000,9,9,9,9),(10,12,13333.33,10,10,10,10);

INSERT INTO product_dispatches (id_dispatches,id_products,quantity,unit_price) VALUES
(1,1,20,9000),(2,2,30,8000),(3,3,15,10000),(4,4,25,12800),(5,5,10,12500),
(6,6,20,10500),(7,7,25,11000),(8,8,15,9500),(9,9,20,17000),(10,10,12,13333.33);

INSERT INTO invoice (id_invoice,customer_name,TAX_ID,email,invoice_date,subtotal,total,taxes,invoice_description,quantities,invoiceUnitPrice,customer_order_id_order) VALUES
(1,'Comercializadora La Costa','900100001','compras1@ejemplo.com','2026-10-17 14:00:00',180000,180000,0,'Order 1',20,9000,1),
(2,'Tienda El Campo','900100002','compras2@ejemplo.com','2026-10-17 14:10:00',240000,240000,0,'Order 2',30,8000,2),
(3,'Supermercado Sucre','900100003','compras3@ejemplo.com','2026-10-17 14:20:00',150000,150000,0,'Order 3',15,10000,3),
(4,'Distribuciones del Norte','900100004','compras4@ejemplo.com','2026-10-17 14:30:00',320000,320000,0,'Order 4',25,12800,4),
(5,'Minimercado Central','900100005','compras5@ejemplo.com','2026-10-17 14:40:00',125000,125000,0,'Order 5',10,12500,5),
(6,'Alimentos Caribe','900100006','compras6@ejemplo.com','2026-10-18 14:00:00',210000,210000,0,'Order 6',20,10500,6),
(7,'Lacteos La Sabana','900100007','compras7@ejemplo.com','2026-10-18 14:10:00',275000,275000,0,'Order 7',25,11000,7),
(8,'Tienda San Jose','900100008','compras8@ejemplo.com','2026-10-18 14:20:00',190000,190000,0,'Order 8',15,9500,8),
(9,'Comercial El Prado','900100009','compras9@ejemplo.com','2026-10-18 14:30:00',340000,340000,0,'Order 9',20,17000,9),
(10,'Mercado Familiar','900100010','compras10@ejemplo.com','2026-10-18 14:40:00',160000,160000,0,'Order 10',12,13333.33,10);

INSERT INTO payment (id_payment,payment_date,payment_status,payment_amount,payment_method,customer_order_id_order) VALUES
(1,'2026-10-17 15:00:00','PAID',180000,'Transfer',1),(2,'2026-10-17 15:10:00','PENDING',240000,'Cash',2),
(3,'2026-10-17 15:20:00','PAID',150000,'Transfer',3),(4,'2026-10-17 15:30:00','PAID',320000,'Card',4),
(5,'2026-10-17 15:40:00','PENDING',125000,'Cash',5),(6,'2026-10-18 15:00:00','PAID',210000,'Transfer',6),
(7,'2026-10-18 15:10:00','PAID',275000,'Card',7),(8,'2026-10-18 15:20:00','PENDING',190000,'Cash',8),
(9,'2026-10-18 15:30:00','PAID',340000,'Transfer',9),(10,'2026-10-18 15:40:00','PAID',160000,'Card',10);

-- ----------------------------------------------------------------
-- Modulo de campo / ganaderia (tablas agregadas al modelo)
-- Orden por dependencias: Veterinarians -> Field_Report;
-- mastitis_details, supplement -> Supplement_history -> Cows.
-- ----------------------------------------------------------------
INSERT INTO mydb.Veterinarians (idVeterinarians,Name,`document`,Phone,Email,Specialty,Professional_registration) VALUES
(1,'Laura Benitez Ortiz','1100200001','3101000001','laura.benitez@sucrelacteo.co','Bovinos de leche','MV-SU-0001'),
(2,'Ricardo Salcedo Pineda','1100200002','3101000002','ricardo.salcedo@sucrelacteo.co','Sanidad animal','MV-SU-0002'),
(3,'Daniela Arrieta Polo','1100200003','3101000003','daniela.arrieta@sucrelacteo.co','Calidad de leche y mastitis','MV-SU-0003');

-- Reportes de campo (datos estructurados; los datos variables van en NoSQL)
INSERT INTO Field_Report (id_report,`date`,milking_type,antibiotic_presence,ambient_humidity,farm_id_farm,Veterinarians_idVeterinarians) VALUES
(1,'2026-10-01','Manual',0,75.5,1,1),(2,'2026-10-01','Mechanical',0,72.0,2,1),
(3,'2026-10-02','Manual',1,80.2,3,2),(4,'2026-10-02','Mechanical',0,77.1,4,2),
(5,'2026-10-03','Manual',0,74.8,5,3),(6,'2026-10-03','Mechanical',0,73.2,6,3),
(7,'2026-10-04','Manual',0,79.0,7,1),(8,'2026-10-04','Mechanical',0,76.4,8,2),
(9,'2026-10-05','Manual',1,81.0,9,3),(10,'2026-10-05','Mechanical',0,70.5,10,1);

-- Mastitis: en el modelo actual el resultado se asocia a la VACA (Cows), no al reporte
INSERT INTO mastitis_details (id_mastitis,mammary,results) VALUES
(1,'Cuarto anterior izquierdo','Sin alteraciones'),(2,'Cuarto posterior derecho','Negativo'),
(3,'Cuarto anterior derecho','Requiere seguimiento'),(4,'Cuarto posterior izquierdo','Negativo'),
(5,'Cuatro cuartos','Sin alteraciones'),(6,'Cuarto anterior izquierdo','Negativo'),
(7,'Cuarto posterior derecho','Sin alteraciones'),(8,'Cuatro cuartos','Negativo'),
(9,'Cuarto anterior derecho','Requiere seguimiento'),(10,'Cuarto posterior izquierdo','Negativo');

INSERT INTO supplement (id_supplement,supplement_name,Unit,Category,Recommended_dose) VALUES
(1,'Sal mineralizada','kg','Mineral',0.10),(2,'Concentrado lacteo','kg','Energetico',4.00),
(3,'Ensilaje de maiz','kg','Forraje',10.00),(4,'Harina de palmiste','kg','Proteico',3.00),
(5,'Bloque nutricional','kg','Mineral',2.00);

-- OJO: Supplement_history.id_history es a la vez PK y FK hacia supplement.id_supplement,
-- por eso cada historial lleva el mismo id del suplemento (1:1).
INSERT INTO Supplement_history (id_history,quantity,`date`,Fed_animals) VALUES
(1,2.00,'2026-10-01',12),(2,5.00,'2026-10-02',18),(3,10.00,'2026-10-03',25),
(4,3.00,'2026-10-04',15),(5,2.00,'2026-10-05',10);

-- Vacas: una por finca 1-10 (cada finca con su productor); reutilizan los 5 historiales
INSERT INTO mydb.Cows (idCows,Breed,EarTag,Status,Weight,Name,Farm_id_farm,Farm_producer_id_producer,mastitis_details_id_mastitis,Supplement_history_id_history) VALUES
(1,'Holstein','SU-0001','Lactancia',520.50,'Luna',1,1,1,1),
(2,'Gyr lechero','SU-0002','Lactancia',455.00,'Estrella',2,2,2,2),
(3,'Girolando','SU-0003','Lactancia',480.25,'Canela',3,3,3,3),
(4,'Pardo Suizo','SU-0004','Seca',540.00,'Paloma',4,4,4,4),
(5,'Holstein','SU-0005','Lactancia',510.75,'Reina',5,5,5,5),
(6,'Girolando','SU-0006','Lactancia',470.00,'Mora',6,6,6,1),
(7,'Gyr lechero','SU-0007','Lactancia',450.10,'Bonita',7,7,7,2),
(8,'Brahman','SU-0008','Lactancia',495.30,'Negra',8,8,8,3),
(9,'Holstein','SU-0009','En tratamiento',525.60,'Perla',9,9,9,4),
(10,'Pardo Suizo','SU-0010','Lactancia',535.90,'Frida',10,10,10,5);

INSERT INTO Paddock (id_paddock,photo_url,Name,Capacity,Status,Farm_id_farm,Farm_producer_id_producer) VALUES
(1,'https://ejemplo.com/potrero1.jpg','Potrero principal',30,'Available',1,1),
(2,'https://ejemplo.com/potrero2.jpg','Zona de pastoreo',25,'Available',2,2),
(3,'https://ejemplo.com/potrero3.jpg','Potrero de rotacion',20,'Occupied',3,3),
(4,'https://ejemplo.com/potrero4.jpg','Pasto mejorado',35,'Available',4,4),
(5,'https://ejemplo.com/potrero5.jpg','Zona de descanso',15,'Resting',5,5),
(6,'https://ejemplo.com/potrero6.jpg','Potrero norte',28,'Available',6,6),
(7,'https://ejemplo.com/potrero7.jpg','Potrero sur',22,'Occupied',7,7),
(8,'https://ejemplo.com/potrero8.jpg','Area de alimentacion',18,'Available',8,8),
(9,'https://ejemplo.com/potrero9.jpg','Potrero de reserva',40,'Resting',9,9),
(10,'https://ejemplo.com/potrero10.jpg','Pasto de corte',32,'Available',10,10);

-- Roles de negocio = actores del PDF (seccion 2), permisos y usuarios de la aplicacion
INSERT INTO role (id_role,role_name,role_description) VALUES
(1,'Productor ganadero','Consulta sus entregas y liquidaciones'),
(2,'Responsable de finca','Registra entregas de la finca'),
(3,'Tecnico de calidad','Registra y consulta controles de calidad'),
(4,'Responsable de centro de acopio','Recibe leche y administra tanques'),
(5,'Operario de produccion','Registra lotes y productos procesados'),
(6,'Responsable de distribucion','Controla despachos y cantidades disponibles'),
(7,'Cliente','Consulta sus pedidos'),
(8,'Administrador','Acceso administrativo');

INSERT INTO mydb.Permission (idPermission,PermissionName,permissionDescription) VALUES
(1,'REGISTRAR_ENTREGA','Registrar entregas de leche'),
(2,'REGISTRAR_CONTROL_CALIDAD','Registrar controles de calidad'),
(3,'CONSULTAR_TRAZABILIDAD','Consultar la cadena finca-lote-despacho'),
(4,'GESTIONAR_LOTES','Crear lotes y productos procesados'),
(5,'GESTIONAR_DISTRIBUCION','Registrar despachos'),
(6,'CONSULTAR_PEDIDOS','Consultar pedidos'),
(7,'ADMINISTRAR_USUARIOS','Administrar usuarios y roles'),
(8,'CONSULTAR_LIQUIDACION','Consultar liquidaciones de leche');

INSERT INTO mydb.Permission_has_role (Permission_idPermission,role_id_role) VALUES
(8,1),(1,2),(8,2),(2,3),(3,3),(1,4),(3,4),(4,5),(3,5),(5,6),(6,6),(3,6),(6,7),
(1,8),(2,8),(3,8),(4,8),(5,8),(6,8),(7,8),(8,8);

INSERT INTO `user` (id_user,user_name,`password`,id_role) VALUES
(1,'productor_demo','hash_demo_productor',1),(2,'finca_demo','hash_demo_finca',2),
(3,'calidad_demo','hash_demo_calidad',3),(4,'acopio_demo','hash_demo_acopio',4),
(5,'produccion_demo','hash_demo_produccion',5),(6,'distribucion_demo','hash_demo_distribucion',6),
(7,'cliente_demo','hash_demo_cliente',7),(8,'admin_demo','hash_demo_admin',8);

COMMIT;

-- Verificacion de volumen (supera 200 filas)
SELECT SUM(cantidad) AS total_registros_insertados FROM (
 SELECT COUNT(*) cantidad FROM address UNION ALL SELECT COUNT(*) FROM producer
 UNION ALL SELECT COUNT(*) FROM customer UNION ALL SELECT COUNT(*) FROM driver
 UNION ALL SELECT COUNT(*) FROM collection_center UNION ALL SELECT COUNT(*) FROM vehicle
 UNION ALL SELECT COUNT(*) FROM Farm UNION ALL SELECT COUNT(*) FROM storage_tanks
 UNION ALL SELECT COUNT(*) FROM collection_route UNION ALL SELECT COUNT(*) FROM milk_reception
 UNION ALL SELECT COUNT(*) FROM controles_calidad UNION ALL SELECT COUNT(*) FROM lote_recepcion
 UNION ALL SELECT COUNT(*) FROM milk_price UNION ALL SELECT COUNT(*) FROM producer_settlement
 UNION ALL SELECT COUNT(*) FROM settlement_details
 UNION ALL SELECT COUNT(*) FROM production_batches UNION ALL SELECT COUNT(*) FROM processed_products
 UNION ALL SELECT COUNT(*) FROM customer_order UNION ALL SELECT COUNT(*) FROM dispatches
 UNION ALL SELECT COUNT(*) FROM order_detail UNION ALL SELECT COUNT(*) FROM product_dispatches
 UNION ALL SELECT COUNT(*) FROM invoice UNION ALL SELECT COUNT(*) FROM payment
 UNION ALL SELECT COUNT(*) FROM Field_Report UNION ALL SELECT COUNT(*) FROM mastitis_details
 UNION ALL SELECT COUNT(*) FROM supplement UNION ALL SELECT COUNT(*) FROM Supplement_history
 UNION ALL SELECT COUNT(*) FROM mydb.Cows UNION ALL SELECT COUNT(*) FROM mydb.Veterinarians
 UNION ALL SELECT COUNT(*) FROM Paddock UNION ALL SELECT COUNT(*) FROM role
 UNION ALL SELECT COUNT(*) FROM mydb.Permission UNION ALL SELECT COUNT(*) FROM mydb.Permission_has_role
 UNION ALL SELECT COUNT(*) FROM `user`
) conteos;

-- ------------------------------------------------
-- 2. UPDATE
-- ------------------------------------------------
START TRANSACTION;
UPDATE processed_products
SET available_quantity_KG = available_quantity_KG - 5
WHERE id_products = 1 AND available_quantity_KG >= 5;

UPDATE customer_order SET order_status = 'IN_PREPARATION'
WHERE id_order IN (2,5,8) AND order_status = 'PENDING';

-- No altera liquidaciones ya calculadas: settlement_details guarda applied_price
UPDATE milk_price SET price_per_liter = price_per_liter + 100
WHERE classification = 'EXCELENTE_TIPO_A';

UPDATE storage_tanks SET current_content_liters = current_content_liters + 100
WHERE id_tank = 1 AND collection_center_id_center = 1
  AND current_content_liters + 100 <= capacity_liters;
COMMIT;

-- ------------------------------------------------
-- 3. DELETE (solo registros hijos de demostracion; nunca recepciones)
-- Paddock y Field_Report no tienen tablas hijas, por eso se pueden borrar.
-- (mastitis_details ya NO sirve para esto: ahora la referencia Cows.)
-- ------------------------------------------------
START TRANSACTION;
DELETE FROM Paddock WHERE id_paddock = 10 AND Farm_id_farm = 10;
COMMIT;

START TRANSACTION;
DELETE FROM Field_Report WHERE id_report = 10 AND farm_id_farm = 10;
ROLLBACK;

-- ================================================================
-- 4. DML - JOIN (retos del PDF)
-- ================================================================

-- JOIN-A. Litros entregados por ganadero con finca y ruta de recoleccion
SELECT
    p.name               AS nombre_productor,
    f.farm_name          AS nombre_finca,
    f.municipality       AS municipio,
    rr.route_name        AS nombre_ruta,
    r.reception_date     AS fecha_recepcion,
    r.liters_delivered   AS litros_entregados
FROM producer p
INNER JOIN Farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN collection_route rr
        ON rr.id_route = r.collection_route_id_route
       AND rr.driver_id_driver = r.collection_route_driver_id_driver
ORDER BY r.reception_date, p.name;

-- JOIN-B. Facturacion mensual por ganadero en las rutas San Jorge y Sabana
-- Solo se factura leche ACEPTADA (la rechazada o pendiente no se paga).
-- Si el docente pide incluir todo, basta quitar la linea del estado.
SELECT
    YEAR(r.reception_date)               AS anio,
    MONTH(r.reception_date)              AS mes,
    p.name                               AS nombre_productor,
    SUM(r.liters_delivered)              AS total_litros,
    ROUND(AVG(r.liters_delivered), 2)    AS promedio_litros_por_entrega,
    COUNT(*)                             AS numero_entregas
FROM producer p
INNER JOIN Farm f
        ON f.producer_id_producer = p.id_producer
INNER JOIN milk_reception r
        ON r.farm_id_farm = f.id_farm
       AND r.farm_producer_id_producer = f.producer_id_producer
INNER JOIN collection_route rr
        ON rr.id_route = r.collection_route_id_route
       AND rr.driver_id_driver = r.collection_route_driver_id_driver
WHERE (rr.route_name LIKE '%San Jorge%' OR rr.route_name LIKE '%Sabana%')
  AND r.estado_recepcion = 'ACEPTADA'
GROUP BY YEAR(r.reception_date), MONTH(r.reception_date), p.id_producer, p.name
ORDER BY total_litros DESC;

-- JOIN-C. Auditoria INVIMA: finca -> calidad -> tanque -> lote -> despacho -> cliente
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
    lp.`yield`               AS rendimiento_kg,
    d.dispatch_date          AS fecha_despacho,
    cl.name                  AS cliente_destino
FROM producer p
INNER JOIN Farm f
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
INNER JOIN Farm f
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
-- Justificacion: el promedio cambia segun la zona (Mojana vs. Sabana). Una
-- subconsulta NO correlacionada daria un unico promedio departamental y
-- compararia una finca de zona inundable contra una de sabana. La
-- correlacion (tf2.municipality = tf.municipality) recalcula el promedio para
-- cada fila usando solo las fincas de su mismo municipio.
WITH total_finca AS (
    SELECT f.id_farm, f.farm_name, f.municipality,
           SUM(r.liters_delivered) AS total_litros
    FROM Farm f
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
SELECT id_products,product_name,available_quantity_KG
FROM processed_products
WHERE available_quantity_KG > (SELECT AVG(available_quantity_KG) FROM processed_products);

-- 6.4 Correlacionada: clientes cuyo total de pedidos supera 200.000
SELECT c.id_customer,c.name
FROM customer c
WHERE (SELECT COALESCE(SUM(pe.total),0) FROM customer_order pe
       WHERE pe.customer_id_customer=c.id_customer) > 200000;

-- 6.5 Litros recibidos por finca (solo fincas con 1.500 L o mas)
SELECT f.id_farm,f.farm_name,SUM(r.liters_delivered) AS litros_recibidos,
       ROUND(AVG(r.temperature),1) AS temperatura_promedio
FROM Farm f JOIN milk_reception r
 ON r.farm_id_farm=f.id_farm AND r.farm_producer_id_producer=f.producer_id_producer
GROUP BY f.id_farm,f.farm_name
HAVING SUM(r.liters_delivered) >= 1500
ORDER BY litros_recibidos DESC;

-- 6.6 Ventas por estado de pedido
SELECT order_status,COUNT(*) AS numero_pedidos,SUM(total) AS valor_total,
       AVG(total) AS promedio_pedido
FROM customer_order GROUP BY order_status;

-- 6.7 Total recaudado por metodo de pago
SELECT payment_method,COUNT(*) AS transacciones,SUM(payment_amount) AS total_recaudado
FROM payment WHERE payment_status='PAID'
GROUP BY payment_method;

-- 6.8 Ventana: clasificacion de productos por inventario
SELECT id_products,product_name,available_quantity_KG,
       ROW_NUMBER() OVER (ORDER BY available_quantity_KG DESC) AS numero_fila,
       RANK() OVER (ORDER BY available_quantity_KG DESC) AS puesto
FROM processed_products;

-- 6.9 Ventana: ranking de productores segun litros recibidos
SELECT productor,litros_totales,
       DENSE_RANK() OVER (ORDER BY litros_totales DESC) AS ranking_productor
FROM (
 SELECT p.id_producer,p.name AS productor,SUM(r.liters_delivered) AS litros_totales
 FROM producer p JOIN Farm f ON f.producer_id_producer=p.id_producer
 JOIN milk_reception r ON r.farm_id_farm=f.id_farm
                      AND r.farm_producer_id_producer=f.producer_id_producer
 GROUP BY p.id_producer,p.name
) resumen;

-- 6.10 NUEVA (modulo de campo): vacas por finca con su ultimo resultado de mastitis
SELECT f.farm_name, c.Name AS vaca, c.Breed, c.Status, m.mammary, m.results AS resultado_mastitis
FROM mydb.Cows c
JOIN Farm f ON f.id_farm = c.Farm_id_farm AND f.producer_id_producer = c.Farm_producer_id_producer
JOIN mastitis_details m ON m.id_mastitis = c.mastitis_details_id_mastitis
ORDER BY f.farm_name;

-- 6.11 NUEVA (modulo de campo): reportes de campo con veterinario y finca
SELECT fr.id_report, fr.`date`, f.farm_name, v.Name AS veterinario, fr.milking_type,
       fr.antibiotic_presence, fr.ambient_humidity
FROM Field_Report fr
JOIN Farm f ON f.id_farm = fr.farm_id_farm
JOIN mydb.Veterinarians v ON v.idVeterinarians = fr.Veterinarians_idVeterinarians
ORDER BY fr.`date`, fr.id_report;

-- ================================================================
-- 7. VALIDACION FINAL
-- ================================================================
SELECT 'Productores' entidad,COUNT(*) total FROM producer
UNION ALL SELECT 'Fincas',COUNT(*) FROM Farm
UNION ALL SELECT 'Recepciones',COUNT(*) FROM milk_reception
UNION ALL SELECT 'Controles de calidad',COUNT(*) FROM controles_calidad
UNION ALL SELECT 'Recepciones sin control',COUNT(*) FROM milk_reception r
        WHERE NOT EXISTS (SELECT 1 FROM controles_calidad c WHERE c.id_recepcion=r.id_reception)
UNION ALL SELECT 'Productos procesados',COUNT(*) FROM processed_products
UNION ALL SELECT 'Pedidos',COUNT(*) FROM customer_order
UNION ALL SELECT 'Vacas',COUNT(*) FROM mydb.Cows
UNION ALL SELECT 'Veterinarios',COUNT(*) FROM mydb.Veterinarians;
