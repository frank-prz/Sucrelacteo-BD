-- MySQL Workbench Forward Engineering

SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- REINICIO: borra los esquemas para poder volver a ejecutar toda la serie 01-10
-- sin errores de duplicados (se ejecuta con FOREIGN_KEY_CHECKS=0, ver arriba).
DROP SCHEMA IF EXISTS `sucre_lacteo`;
DROP SCHEMA IF EXISTS `mydb`;

-- -----------------------------------------------------
-- Schema mydb
-- -----------------------------------------------------

-- -----------------------------------------------------
-- Schema mydb
-- -----------------------------------------------------
CREATE SCHEMA IF NOT EXISTS `mydb` DEFAULT CHARACTER SET utf8 ;
-- -----------------------------------------------------
-- Schema sucre_lacteo
-- -----------------------------------------------------

-- -----------------------------------------------------
-- Schema sucre_lacteo
-- -----------------------------------------------------
CREATE SCHEMA IF NOT EXISTS `sucre_lacteo` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci ;
USE `mydb` ;

-- -----------------------------------------------------
-- Table `mydb`.`Permission`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `mydb`.`Permission` (
  `idPermission` INT NOT NULL,
  `PermissionName` VARCHAR(100) NOT NULL,
  `permissionDescription` VARCHAR(200) NOT NULL,
  PRIMARY KEY (`idPermission`),
  UNIQUE INDEX `PermissionName_UNIQUE` (`PermissionName` ASC) VISIBLE)
ENGINE = InnoDB;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`role`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`role` (
  `id_role` INT NOT NULL AUTO_INCREMENT,
  `role_name` VARCHAR(100) NOT NULL,
  `role_description` VARCHAR(200) NOT NULL,
  PRIMARY KEY (`id_role`),
  UNIQUE INDEX `role_name` (`role_name` ASC) VISIBLE)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `mydb`.`Permission_has_role`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `mydb`.`Permission_has_role` (
  `Permission_idPermission` INT NOT NULL,
  `role_id_role` INT NOT NULL,
  PRIMARY KEY (`Permission_idPermission`, `role_id_role`),
  INDEX `fk_Permission_has_role_role1_idx` (`role_id_role` ASC) VISIBLE,
  INDEX `fk_Permission_has_role_Permission_idx` (`Permission_idPermission` ASC) VISIBLE,
  CONSTRAINT `fk_Permission_has_role_Permission`
    FOREIGN KEY (`Permission_idPermission`)
    REFERENCES `mydb`.`Permission` (`idPermission`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_Permission_has_role_role1`
    FOREIGN KEY (`role_id_role`)
    REFERENCES `sucre_lacteo`.`role` (`id_role`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`producer`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`producer` (
  `id_producer` INT NOT NULL AUTO_INCREMENT,
  `name` VARCHAR(100) NOT NULL,
  `document` VARCHAR(20) NOT NULL,
  `phone` VARCHAR(20) NULL DEFAULT NULL,
  `address` VARCHAR(150) NULL DEFAULT NULL,
  PRIMARY KEY (`id_producer`),
  UNIQUE INDEX `document` (`document` ASC) VISIBLE)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`Farm`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`Farm` (
  `id_farm` INT NOT NULL AUTO_INCREMENT,
  `farm_name` VARCHAR(100) NOT NULL,
  `municipality` VARCHAR(80) NOT NULL,
  `rural_district` VARCHAR(80) NULL DEFAULT NULL,
  `producer_id_producer` INT NOT NULL,
  PRIMARY KEY (`id_farm`, `producer_id_producer`),
  INDEX `fk_farm_producer1_idx` (`producer_id_producer` ASC) VISIBLE,
  CONSTRAINT `fk_farm_producer1`
    FOREIGN KEY (`producer_id_producer`)
    REFERENCES `sucre_lacteo`.`producer` (`id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`mastitis_details`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`mastitis_details` (
  `id_mastitis` INT NOT NULL AUTO_INCREMENT,
  `mammary` VARCHAR(100) NULL DEFAULT NULL,
  `results` VARCHAR(255) NULL DEFAULT NULL,
  PRIMARY KEY (`id_mastitis`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`supplement`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`supplement` (
  `id_supplement` INT NOT NULL AUTO_INCREMENT,
  `supplement_name` VARCHAR(100) NOT NULL,
  `Unit` VARCHAR(50) NOT NULL,
  `Category` VARCHAR(50) NOT NULL,
  `Recommended_dose` DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (`id_supplement`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`Supplement_history`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`Supplement_history` (
  `id_history` INT NOT NULL,
  `quantity` DECIMAL(10,2) NOT NULL,
  `date` DATE NOT NULL,
  `Fed_animals` INT NOT NULL,
  PRIMARY KEY (`id_history`),
  INDEX `fk_suprep_supplement` (`id_history` ASC) VISIBLE,
  CONSTRAINT `fk_suprep_supplement`
    FOREIGN KEY (`id_history`)
    REFERENCES `sucre_lacteo`.`supplement` (`id_supplement`)
    ON DELETE RESTRICT
    ON UPDATE CASCADE)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `mydb`.`Cows`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `mydb`.`Cows` (
  `idCows` INT NOT NULL,
  `Breed` VARCHAR(80) NOT NULL,
  `EarTag` VARCHAR(40) NOT NULL,
  `Status` VARCHAR(40) NOT NULL,
  `Weight` DECIMAL(5,2) NULL,
  `Name` VARCHAR(100) NULL,
  `Farm_id_farm` INT NOT NULL,
  `Farm_producer_id_producer` INT NOT NULL,
  `mastitis_details_id_mastitis` INT NOT NULL,
  `Supplement_history_id_history` INT NOT NULL,
  PRIMARY KEY (`idCows`, `Farm_id_farm`, `Farm_producer_id_producer`, `mastitis_details_id_mastitis`, `Supplement_history_id_history`),
  UNIQUE INDEX `EarTag_UNIQUE` (`EarTag` ASC) VISIBLE,
  INDEX `fk_Cows_Farm1_idx` (`Farm_id_farm` ASC, `Farm_producer_id_producer` ASC) VISIBLE,
  INDEX `fk_Cows_mastitis_details1_idx` (`mastitis_details_id_mastitis` ASC) VISIBLE,
  INDEX `fk_Cows_Supplement_history1_idx` (`Supplement_history_id_history` ASC) VISIBLE,
  CONSTRAINT `fk_Cows_Farm1`
    FOREIGN KEY (`Farm_id_farm` , `Farm_producer_id_producer`)
    REFERENCES `sucre_lacteo`.`Farm` (`id_farm` , `producer_id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_Cows_mastitis_details1`
    FOREIGN KEY (`mastitis_details_id_mastitis`)
    REFERENCES `sucre_lacteo`.`mastitis_details` (`id_mastitis`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_Cows_Supplement_history1`
    FOREIGN KEY (`Supplement_history_id_history`)
    REFERENCES `sucre_lacteo`.`Supplement_history` (`id_history`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;


-- -----------------------------------------------------
-- Table `mydb`.`Veterinarians`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `mydb`.`Veterinarians` (
  `idVeterinarians` INT NOT NULL,
  `Name` VARCHAR(200) NOT NULL,
  `document` INT NOT NULL,
  `Phone` INT NOT NULL,
  `Email` VARCHAR(200) NOT NULL,
  `Specialty` VARCHAR(150) NOT NULL,
  `Professional_registration` VARCHAR(200) NOT NULL,
  PRIMARY KEY (`idVeterinarians`),
  UNIQUE INDEX `Phone_UNIQUE` (`Phone` ASC) VISIBLE,
  UNIQUE INDEX `Email_UNIQUE` (`Email` ASC) VISIBLE,
  UNIQUE INDEX `document_UNIQUE` (`document` ASC) VISIBLE,
  UNIQUE INDEX `Professional_registration_UNIQUE` (`Professional_registration` ASC) VISIBLE)
ENGINE = InnoDB;

USE `sucre_lacteo` ;

-- -----------------------------------------------------
-- Table `sucre_lacteo`.`address`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`address` (
  `id_address` INT NOT NULL AUTO_INCREMENT,
  `country` VARCHAR(60) NOT NULL,
  `department` VARCHAR(60) NOT NULL,
  `city` VARCHAR(60) NOT NULL,
  `postal_code` VARCHAR(15) NULL DEFAULT NULL,
  PRIMARY KEY (`id_address`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`collection_center`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`collection_center` (
  `id_center` INT NOT NULL AUTO_INCREMENT,
  `center_name` VARCHAR(100) NOT NULL,
  `status` VARCHAR(30) NOT NULL DEFAULT 'ACTIVE',
  `address_id_address` INT NOT NULL,
  PRIMARY KEY (`id_center`, `address_id_address`),
  INDEX `fk_collection_center_address1_idx` (`address_id_address` ASC) VISIBLE,
  CONSTRAINT `fk_collection_center_address1`
    FOREIGN KEY (`address_id_address`)
    REFERENCES `sucre_lacteo`.`address` (`id_address`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`customer`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`customer` (
  `id_customer` INT NOT NULL AUTO_INCREMENT,
  `name` VARCHAR(100) NOT NULL,
  `cell` VARCHAR(20) NULL DEFAULT NULL,
  `identification` VARCHAR(20) NOT NULL,
  `address_id_address` INT NOT NULL,
  PRIMARY KEY (`id_customer`, `address_id_address`),
  UNIQUE INDEX `identification` (`identification` ASC) VISIBLE,
  INDEX `fk_customer_address1_idx` (`address_id_address` ASC) VISIBLE,
  CONSTRAINT `fk_customer_address1`
    FOREIGN KEY (`address_id_address`)
    REFERENCES `sucre_lacteo`.`address` (`id_address`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`driver`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`driver` (
  `id_driver` INT NOT NULL AUTO_INCREMENT,
  `name` VARCHAR(100) NOT NULL,
  `phone` VARCHAR(20) NULL DEFAULT NULL,
  PRIMARY KEY (`id_driver`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`dispatches`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`dispatches` (
  `id_dispatches` INT NOT NULL AUTO_INCREMENT,
  `destination` VARCHAR(150) NOT NULL,
  `dispatch_date` DATETIME NOT NULL,
  PRIMARY KEY (`id_dispatches`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`storage_tanks`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`storage_tanks` (
  `id_tank` INT NOT NULL AUTO_INCREMENT,
  `capacity_liters` DECIMAL(10,2) NOT NULL,
  `current_content_liters` DECIMAL(10,2) NOT NULL DEFAULT '0.00',
  `collection_center_id_center` INT NOT NULL,
  PRIMARY KEY (`id_tank`, `collection_center_id_center`),
  INDEX `fk_storage_tanks_collection_center1_idx` (`collection_center_id_center` ASC) VISIBLE,
  CONSTRAINT `fk_storage_tanks_collection_center1`
    FOREIGN KEY (`collection_center_id_center`)
    REFERENCES `sucre_lacteo`.`collection_center` (`id_center`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`production_batches`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`production_batches` (
  `id_batch` INT NOT NULL AUTO_INCREMENT,
  `production_date` DATE NOT NULL,
  `product_type` VARCHAR(80) NOT NULL,
  `yield` DECIMAL(6,2) NULL DEFAULT NULL,
  `batch_status` VARCHAR(30) NULL DEFAULT NULL,
  `storage_tanks_id_tank` INT NOT NULL,
  `storage_tanks_collection_center_id_center` INT NOT NULL,
  PRIMARY KEY (`id_batch`, `storage_tanks_id_tank`, `storage_tanks_collection_center_id_center`),
  INDEX `fk_production_batches_storage_tanks1_idx` (`storage_tanks_id_tank` ASC, `storage_tanks_collection_center_id_center` ASC) VISIBLE,
  CONSTRAINT `fk_production_batches_storage_tanks1`
    FOREIGN KEY (`storage_tanks_id_tank` , `storage_tanks_collection_center_id_center`)
    REFERENCES `sucre_lacteo`.`storage_tanks` (`id_tank` , `collection_center_id_center`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`processed_products`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`processed_products` (
  `id_products` INT NOT NULL AUTO_INCREMENT,
  `product_name` VARCHAR(100) NOT NULL,
  `produced_quantity_KG` DECIMAL(10,2) NOT NULL,
  `available_quantity_KG` DECIMAL(10,2) NOT NULL,
  `production_batches_id_batch` INT NOT NULL,
  `production_batches_storage_tanks_id_tank` INT NOT NULL,
  `production_batches_storage_tanks_collection_center_id_center` INT NOT NULL,
  PRIMARY KEY (`id_products`, `production_batches_id_batch`, `production_batches_storage_tanks_id_tank`, `production_batches_storage_tanks_collection_center_id_center`),
  INDEX `fk_processed_products_production_batches1_idx` (`production_batches_id_batch` ASC, `production_batches_storage_tanks_id_tank` ASC, `production_batches_storage_tanks_collection_center_id_center` ASC) VISIBLE,
  CONSTRAINT `fk_processed_products_production_batches1`
    FOREIGN KEY (`production_batches_id_batch` , `production_batches_storage_tanks_id_tank` , `production_batches_storage_tanks_collection_center_id_center`)
    REFERENCES `sucre_lacteo`.`production_batches` (`id_batch` , `storage_tanks_id_tank` , `storage_tanks_collection_center_id_center`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`product_dispatches`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`product_dispatches` (
  `id_dispatches` INT NOT NULL,
  `id_products` INT NOT NULL,
  `quantity` DECIMAL(10,2) NOT NULL,
  `unit_price` DECIMAL(12,2) NOT NULL,
  PRIMARY KEY (`id_dispatches`, `id_products`),
  INDEX `fk_pd_product` (`id_products` ASC) VISIBLE,
  CONSTRAINT `fk_pd_dispatch`
    FOREIGN KEY (`id_dispatches`)
    REFERENCES `sucre_lacteo`.`dispatches` (`id_dispatches`)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT `fk_pd_product`
    FOREIGN KEY (`id_products`)
    REFERENCES `sucre_lacteo`.`processed_products` (`id_products`)
    ON DELETE RESTRICT
    ON UPDATE CASCADE)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`customer_order`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`customer_order` (
  `id_order` INT NOT NULL AUTO_INCREMENT,
  `order_date` DATETIME NOT NULL,
  `order_status` VARCHAR(30) NOT NULL DEFAULT 'PENDING',
  `total` DECIMAL(14,2) NOT NULL DEFAULT '0.00',
  `customer_id_customer` INT NOT NULL,
  PRIMARY KEY (`id_order`, `customer_id_customer`),
  INDEX `fk_customer_order_customer1_idx` (`customer_id_customer` ASC) VISIBLE,
  CONSTRAINT `fk_customer_order_customer1`
    FOREIGN KEY (`customer_id_customer`)
    REFERENCES `sucre_lacteo`.`customer` (`id_customer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`order_detail`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`order_detail` (
  `id_OrderDetails` INT NOT NULL AUTO_INCREMENT,
  `requested_quantity` DECIMAL(10,2) NOT NULL,
  `unit_price` DECIMAL(12,2) NOT NULL,
  `processed_products_id_products` INT NOT NULL,
  `customer_order_id_order` INT NOT NULL,
  `customer_order_customer_id_customer` INT NOT NULL,
  `dispatches_id_dispatches` INT NOT NULL,
  PRIMARY KEY (`id_OrderDetails`, `processed_products_id_products`, `customer_order_id_order`, `customer_order_customer_id_customer`, `dispatches_id_dispatches`),
  INDEX `fk_order_detail_processed_products1_idx` (`processed_products_id_products` ASC) VISIBLE,
  INDEX `fk_order_detail_customer_order1_idx` (`customer_order_id_order` ASC, `customer_order_customer_id_customer` ASC) VISIBLE,
  INDEX `fk_order_detail_dispatches1_idx` (`dispatches_id_dispatches` ASC) VISIBLE,
  CONSTRAINT `fk_order_detail_processed_products1`
    FOREIGN KEY (`processed_products_id_products`)
    REFERENCES `sucre_lacteo`.`processed_products` (`id_products`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_order_detail_customer_order1`
    FOREIGN KEY (`customer_order_id_order` , `customer_order_customer_id_customer`)
    REFERENCES `sucre_lacteo`.`customer_order` (`id_order` , `customer_id_customer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_order_detail_dispatches1`
    FOREIGN KEY (`dispatches_id_dispatches`)
    REFERENCES `sucre_lacteo`.`dispatches` (`id_dispatches`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`milk_price`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`milk_price` (
  `id_price` INT NOT NULL AUTO_INCREMENT,
  `classification` VARCHAR(50) NOT NULL,
  `price_per_liter` DECIMAL(10,2) NOT NULL,
  `validity_start_date` DATE NOT NULL,
  `validity_end_date` DATE NULL DEFAULT NULL,
  PRIMARY KEY (`id_price`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`collection_route`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`collection_route` (
  `id_route` INT NOT NULL AUTO_INCREMENT,
  `route_name` VARCHAR(100) NOT NULL,
  `driver_id_driver` INT NOT NULL,
  `collection_center_id_center` INT NOT NULL,
  `collection_center_address_id_address` INT NOT NULL,
  PRIMARY KEY (`id_route`, `driver_id_driver`, `collection_center_id_center`, `collection_center_address_id_address`),
  INDEX `fk_collection_route_driver1_idx` (`driver_id_driver` ASC) VISIBLE,
  INDEX `fk_collection_route_collection_center1_idx` (`collection_center_id_center` ASC, `collection_center_address_id_address` ASC) VISIBLE,
  CONSTRAINT `fk_collection_route_driver1`
    FOREIGN KEY (`driver_id_driver`)
    REFERENCES `sucre_lacteo`.`driver` (`id_driver`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_collection_route_collection_center1`
    FOREIGN KEY (`collection_center_id_center` , `collection_center_address_id_address`)
    REFERENCES `sucre_lacteo`.`collection_center` (`id_center` , `address_id_address`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`vehicle`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`vehicle` (
  `license_plate` VARCHAR(10) NOT NULL,
  `vehicle_type` VARCHAR(50) NOT NULL,
  `capacity_liters` DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (`license_plate`))
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`milk_reception`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`milk_reception` (
  `id_reception` INT NOT NULL AUTO_INCREMENT,
  `reception_date` DATETIME NOT NULL,
  `liters_delivered` DECIMAL(10,2) NOT NULL,
  `temperature` DECIMAL(4,1) NULL DEFAULT NULL,
  `farm_id_farm` INT NOT NULL,
  `farm_producer_id_producer` INT NOT NULL,
  `collection_route_id_route` INT NOT NULL,
  `collection_route_driver_id_driver` INT NOT NULL,
  `vehicle_license_plate` VARCHAR(10) NOT NULL,
  `storage_tanks_id_tank` INT NOT NULL,
  `storage_tanks_collection_center_id_center` INT NOT NULL,
  PRIMARY KEY (`id_reception`, `farm_id_farm`, `farm_producer_id_producer`, `collection_route_id_route`, `collection_route_driver_id_driver`, `vehicle_license_plate`, `storage_tanks_id_tank`, `storage_tanks_collection_center_id_center`),
  INDEX `fk_milk_reception_farm1_idx` (`farm_id_farm` ASC, `farm_producer_id_producer` ASC) VISIBLE,
  INDEX `fk_milk_reception_collection_route1_idx` (`collection_route_id_route` ASC, `collection_route_driver_id_driver` ASC) VISIBLE,
  INDEX `fk_milk_reception_vehicle1_idx` (`vehicle_license_plate` ASC) VISIBLE,
  INDEX `fk_milk_reception_storage_tanks1_idx` (`storage_tanks_id_tank` ASC, `storage_tanks_collection_center_id_center` ASC) VISIBLE,
  CONSTRAINT `fk_milk_reception_farm1`
    FOREIGN KEY (`farm_id_farm` , `farm_producer_id_producer`)
    REFERENCES `sucre_lacteo`.`Farm` (`id_farm` , `producer_id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_milk_reception_collection_route1`
    FOREIGN KEY (`collection_route_id_route` , `collection_route_driver_id_driver`)
    REFERENCES `sucre_lacteo`.`collection_route` (`id_route` , `driver_id_driver`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_milk_reception_vehicle1`
    FOREIGN KEY (`vehicle_license_plate`)
    REFERENCES `sucre_lacteo`.`vehicle` (`license_plate`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_milk_reception_storage_tanks1`
    FOREIGN KEY (`storage_tanks_id_tank` , `storage_tanks_collection_center_id_center`)
    REFERENCES `sucre_lacteo`.`storage_tanks` (`id_tank` , `collection_center_id_center`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`producer_settlement`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`producer_settlement` (
  `id_settlement` INT NOT NULL AUTO_INCREMENT,
  `start_date` DATE NOT NULL,
  `end_date` DATE NOT NULL,
  `total_liters` DECIMAL(12,2) NOT NULL DEFAULT '0.00',
  `total_amount_payable` DECIMAL(14,2) NOT NULL DEFAULT '0.00',
  `payment_status` VARCHAR(30) NOT NULL DEFAULT 'PENDING',
  `producer_id_producer` INT NOT NULL,
  PRIMARY KEY (`id_settlement`, `producer_id_producer`),
  INDEX `fk_producer_settlement_producer1_idx` (`producer_id_producer` ASC) VISIBLE,
  CONSTRAINT `fk_producer_settlement_producer1`
    FOREIGN KEY (`producer_id_producer`)
    REFERENCES `sucre_lacteo`.`producer` (`id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`settlement_details`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`settlement_details` (
  `id_settlement_details` INT NOT NULL AUTO_INCREMENT,
  `liters` DECIMAL(10,2) NOT NULL,
  `applied_price` DECIMAL(10,2) NOT NULL,
  `sub_total` DECIMAL(14,2) NOT NULL,
  `milk_price_id_price` INT NOT NULL,
  `milk_reception_id_reception` INT NOT NULL,
  `milk_reception_farm_id_farm` INT NOT NULL,
  `milk_reception_farm_producer_id_producer` INT NOT NULL,
  `producer_settlement_id_settlement` INT NOT NULL,
  `producer_settlement_producer_id_producer` INT NOT NULL,
  PRIMARY KEY (`id_settlement_details`, `milk_price_id_price`, `milk_reception_id_reception`, `milk_reception_farm_id_farm`, `milk_reception_farm_producer_id_producer`, `producer_settlement_id_settlement`, `producer_settlement_producer_id_producer`),
  INDEX `fk_settlement_details_milk_price1_idx` (`milk_price_id_price` ASC) VISIBLE,
  INDEX `fk_settlement_details_milk_reception1_idx` (`milk_reception_id_reception` ASC, `milk_reception_farm_id_farm` ASC, `milk_reception_farm_producer_id_producer` ASC) VISIBLE,
  INDEX `fk_settlement_details_producer_settlement1_idx` (`producer_settlement_id_settlement` ASC, `producer_settlement_producer_id_producer` ASC) VISIBLE,
  CONSTRAINT `fk_settlement_details_milk_price1`
    FOREIGN KEY (`milk_price_id_price`)
    REFERENCES `sucre_lacteo`.`milk_price` (`id_price`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_settlement_details_milk_reception1`
    FOREIGN KEY (`milk_reception_id_reception` , `milk_reception_farm_id_farm` , `milk_reception_farm_producer_id_producer`)
    REFERENCES `sucre_lacteo`.`milk_reception` (`id_reception` , `farm_id_farm` , `farm_producer_id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_settlement_details_producer_settlement1`
    FOREIGN KEY (`producer_settlement_id_settlement` , `producer_settlement_producer_id_producer`)
    REFERENCES `sucre_lacteo`.`producer_settlement` (`id_settlement` , `producer_id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`invoice`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`invoice` (
  `id_invoice` INT NOT NULL AUTO_INCREMENT,
  `customer_name` VARCHAR(100) NOT NULL,
  `TAX_ID` VARCHAR(20) NOT NULL,
  `email` VARCHAR(100) NULL DEFAULT NULL,
  `invoice_date` DATETIME NOT NULL,
  `subtotal` DECIMAL(14,2) NOT NULL,
  `total` DECIMAL(14,2) NOT NULL,
  `taxes` DECIMAL(14,2) NOT NULL DEFAULT '0.00',
  `invoice_description` VARCHAR(255) NULL DEFAULT NULL,
  `quantities` DECIMAL(10,2) NULL DEFAULT NULL,
  `invoiceUnitPrice` DECIMAL(12,2) NULL DEFAULT NULL,
  `customer_order_id_order` INT NOT NULL,
  PRIMARY KEY (`id_invoice`, `customer_order_id_order`),
  INDEX `fk_invoice_customer_order1_idx` (`customer_order_id_order` ASC) VISIBLE,
  CONSTRAINT `fk_invoice_customer_order1`
    FOREIGN KEY (`customer_order_id_order`)
    REFERENCES `sucre_lacteo`.`customer_order` (`id_order`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`Paddock`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`Paddock` (
  `id_paddock` INT NOT NULL AUTO_INCREMENT,
  `photo_url` VARCHAR(255) NOT NULL,
  `Name` VARCHAR(255) NOT NULL,
  `Capacity` INT NOT NULL,
  `Status` VARCHAR(45) NOT NULL DEFAULT 'Available',
  `Farm_id_farm` INT NOT NULL,
  `Farm_producer_id_producer` INT NOT NULL,
  PRIMARY KEY (`id_paddock`, `Farm_id_farm`, `Farm_producer_id_producer`),
  INDEX `fk_Paddock_Farm1_idx` (`Farm_id_farm` ASC, `Farm_producer_id_producer` ASC) VISIBLE,
  CONSTRAINT `fk_Paddock_Farm1`
    FOREIGN KEY (`Farm_id_farm` , `Farm_producer_id_producer`)
    REFERENCES `sucre_lacteo`.`Farm` (`id_farm` , `producer_id_producer`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`payment`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`payment` (
  `id_payment` INT NOT NULL AUTO_INCREMENT,
  `payment_date` DATETIME NOT NULL,
  `payment_status` VARCHAR(30) NOT NULL,
  `payment_amount` DECIMAL(14,2) NOT NULL,
  `payment_method` VARCHAR(40) NOT NULL,
  `customer_order_id_order` INT NOT NULL,
  PRIMARY KEY (`id_payment`, `customer_order_id_order`),
  INDEX `fk_payment_customer_order1_idx` (`customer_order_id_order` ASC) VISIBLE,
  CONSTRAINT `fk_payment_customer_order1`
    FOREIGN KEY (`customer_order_id_order`)
    REFERENCES `sucre_lacteo`.`customer_order` (`id_order`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`Field_Report`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`Field_Report` (
  `id_report` INT NOT NULL AUTO_INCREMENT,
  `date` DATE NOT NULL,
  `milking_type` VARCHAR(50) NULL DEFAULT NULL,
  `antibiotic_presence` TINYINT(1) NOT NULL DEFAULT '0',
  `ambient_humidity` DECIMAL(5,2) NULL DEFAULT NULL,
  `farm_id_farm` INT NOT NULL,
  `Veterinarians_idVeterinarians` INT NOT NULL,
  PRIMARY KEY (`id_report`, `farm_id_farm`, `Veterinarians_idVeterinarians`),
  INDEX `fk_field_report_farm1_idx` (`farm_id_farm` ASC) VISIBLE,
  INDEX `fk_Field_Report_Veterinarians1_idx` (`Veterinarians_idVeterinarians` ASC) VISIBLE,
  CONSTRAINT `fk_field_report_farm1`
    FOREIGN KEY (`farm_id_farm`)
    REFERENCES `sucre_lacteo`.`Farm` (`id_farm`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_Field_Report_Veterinarians1`
    FOREIGN KEY (`Veterinarians_idVeterinarians`)
    REFERENCES `mydb`.`Veterinarians` (`idVeterinarians`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


-- -----------------------------------------------------
-- Table `sucre_lacteo`.`user`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `sucre_lacteo`.`user` (
  `id_user` INT NOT NULL AUTO_INCREMENT,
  `user_name` VARCHAR(60) NOT NULL,
  `password` VARCHAR(255) NOT NULL,
  `id_role` INT NOT NULL,
  PRIMARY KEY (`id_user`),
  UNIQUE INDEX `user_name` (`user_name` ASC) VISIBLE,
  INDEX `fk_user_role` (`id_role` ASC) VISIBLE,
  CONSTRAINT `fk_user_role`
    FOREIGN KEY (`id_role`)
    REFERENCES `sucre_lacteo`.`role` (`id_role`)
    ON DELETE RESTRICT
    ON UPDATE CASCADE)
ENGINE = InnoDB
DEFAULT CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;


SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;
