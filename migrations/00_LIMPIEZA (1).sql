-- ================================================================
-- SUCRE_LACTEO (PostgreSQL) - 00 LIMPIEZA
-- Borra TODO lo que dejó la migración anterior para empezar de cero.
-- Ejecutar conectado a la base de datos donde vas a trabajar
-- (por ejemplo una base llamada "sucre_lacteo"), NO a "postgres" si
-- ahí tienes otras cosas.
--
-- Qué hace:
--   1. Borra los esquemas sucre_lacteo y mydb (con todo su contenido:
--      tablas, vistas, funciones, procedimientos, triggers, datos).
--   2. Borra los roles/usuarios que crea el archivo 08 (DCL).
-- Es seguro ejecutarlo varias veces.
-- ================================================================

-- 1. Esquemas (CASCADE borra tablas, vistas, funciones, triggers...)
DROP SCHEMA IF EXISTS sucre_lacteo CASCADE;
DROP SCHEMA IF EXISTS mydb         CASCADE;

-- 2. Roles y usuarios del DCL (si existen). Los roles son del SERVIDOR, no de una
--    base: si uno aún tiene permisos en otra base, se conserva y el 08 lo reconfigura.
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

-- ----------------------------------------------------------------
-- OPCIONAL: si la migración anterior dejó las tablas sueltas en el
-- esquema "public" (mismos nombres), descomenta y ejecuta esto.
-- OJO: borra esas tablas de public; no lo uses si tienes otras tablas ahí.
-- ----------------------------------------------------------------
-- DROP TABLE IF EXISTS public.address, public.collection_center, public.collection_route,
--   public.controles_calidad, public.cows, public.customer, public.customer_order,
--   public.dispatches, public.driver, public.farm, public.field_report, public.invoice,
--   public.lote_recepcion, public.mastitis_details, public.milk_price, public.milk_reception,
--   public.paddock, public.payment, public.permission, public.permission_has_role,
--   public.processed_products, public.product_dispatches, public.production_batches,
--   public.producer, public.producer_settlement, public.role, public.settlement_details,
--   public.storage_tanks, public.supplement, public.supplement_history, public."user",
--   public.vehicle, public.veterinarians, public.auditoria_controles_calidad,
--   public.usuario_externo CASCADE;

-- ----------------------------------------------------------------
-- OPCIONAL: si prefieres borrar la BASE DE DATOS completa y recrearla,
-- conéctate a la base "postgres" (otra distinta a la que vas a borrar)
-- y ejecuta estas dos líneas (cada una sola, no en el mismo bloque):
--   DROP DATABASE IF EXISTS sucre_lacteo WITH (FORCE);
--   CREATE DATABASE sucre_lacteo ENCODING 'UTF8';
-- Luego conéctate a sucre_lacteo y sigue con el archivo 01.
-- ----------------------------------------------------------------
