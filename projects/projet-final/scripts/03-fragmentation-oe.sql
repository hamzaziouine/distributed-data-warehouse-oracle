-- =============================================================================
-- SCRIPT 03 : FRAGMENTATION HORIZONTALE DU SCHEMA OE
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Fragmentation HORIZONTALE du schéma OE par région géographique.
--                Chaque fragment contient les mêmes colonnes mais des lignes
--                différentes selon la région du client.
--
--                Mapping régions :
--                  PDB1 / OE_US    : region_id = 20 (Amérique)
--                  PDB2 / OE_EU    : region_id IN (10, 50) (Europe + Moyen-Orient)
--                  PDB3 / OE_AS    : region_id = 30 (Asie-Pacifique)
--
--                Tables fragmentées :
--                  CUSTOMERS, ORDERS, ORDER_ITEMS, WAREHOUSES, INVENTORIES
--
-- NOTE IMPORTANTE : OE.CUSTOMERS utilise un type objet (cust_address).
--                   Ce type ne peut pas transiter via DB Link.
--                   Les colonnes sont donc APLATIES (flatten) en colonnes
--                   scalaires individuelles dans tous les fragments.
--
-- Ordre        : Exécuter après 02-db-links.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : FRAGMENT OE_US DANS PDB1 (Amérique - region_id = 20)
-- =============================================================================

CONNECT oe_us/Welcome1@pdb1
-- Se connecter en tant qu'OE_US pour créer les objets dans ce schéma
-- (exécuter les CREATE TABLE/AS SELECT ci-dessous connecté en OE_US
--  ou en tant que SYSDBA avec le préfixe oe_us.)

-- Nettoyage idempotent
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('CUSTOMERS_US','ORDERS_US','ORDER_ITEMS_US',
                                 'WAREHOUSES_US','INVENTORIES_US')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE oe_us.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Fragment CUSTOMERS_US : clients américains (region_id = 20)
-- Colonnes aplaties : cust_address devient street_address, postal_code,
--                     city, state_province, country_id scalaires
-- -------------------------------------------------------
CREATE TABLE oe_us.customers_us AS
SELECT
    c.customer_id,
    c.cust_first_name,
    c.cust_last_name,
    c.credit_limit,
    c.cust_email,
    -- Aplatissement du type objet cust_address
    c.cust_address.street_address AS street_address,
    c.cust_address.postal_code    AS postal_code,
    c.cust_address.city           AS city,
    c.cust_address.state_province AS state_province,
    c.cust_address.country_id     AS country_id,
    c.account_mgr_id,
    c.date_of_birth,
    c.marital_status,
    c.gender,
    c.income_level
FROM  oe.customers  c
JOIN  hr.countries  co ON co.country_id  = c.cust_address.country_id
JOIN  hr.regions     r  ON r.region_id = co.region_id
                       AND r.region_id    = 20;
-- Amérique uniquement

-- Intégrité garantie par la clause WHERE du CTAS
-- Oracle ne supporte pas les sous-requêtes dans les contraintes CHECK (ORA-02251).
-- La cohérence régionale est assurée par les jointures de filtrage dans le SELECT ci-dessus.

-- Index sur customer_id (clé primaire logique)
ALTER TABLE oe_us.customers_us ADD CONSTRAINT pk_customers_us PRIMARY KEY (customer_id);
CREATE INDEX oe_us.idx_cust_us_country ON oe_us.customers_us (country_id);
-- -------------------------------------------------------
-- Fragment ORDERS_US : commandes des clients américains
-- -------------------------------------------------------
CREATE TABLE oe_us.orders_us AS
SELECT o.*
FROM   oe.orders o
WHERE  o.customer_id IN (
    SELECT c.customer_id
    FROM   oe.customers c
    JOIN   hr.countries co ON co.country_id = c.cust_address.country_id
    JOIN   hr.regions    r ON r.region_id = co.region_id
    WHERE  r.region_id = 20
);

ALTER TABLE oe_us.orders_us ADD CONSTRAINT pk_orders_us PRIMARY KEY (order_id);
CREATE INDEX oe_us.idx_orders_us_cust ON oe_us.orders_us (customer_id);
CREATE INDEX oe_us.idx_orders_us_date ON oe_us.orders_us (order_date);
-- -------------------------------------------------------
-- Fragment ORDER_ITEMS_US : lignes de commandes américaines
-- -------------------------------------------------------
CREATE TABLE oe_us.order_items_us AS
SELECT oi.*
FROM   oe.order_items oi
WHERE  oi.order_id IN (
    SELECT o.order_id
    FROM   oe.orders o
    WHERE  o.customer_id IN (
        SELECT c.customer_id
        FROM   oe.customers c
        JOIN   hr.countries co ON co.country_id = c.cust_address.country_id
        JOIN   hr.regions    r ON r.region_id = co.region_id
        WHERE  r.region_id = 20
    )
);

ALTER TABLE oe_us.order_items_us
    ADD CONSTRAINT pk_order_items_us PRIMARY KEY (order_id, line_item_id);
CREATE INDEX oe_us.idx_oi_us_prod ON oe_us.order_items_us (product_id);
-- -------------------------------------------------------
-- Fragment WAREHOUSES_US : entrepôts américains
-- -------------------------------------------------------
CREATE TABLE oe_us.warehouses_us AS
SELECT w.*
FROM   oe.warehouses w
JOIN   hr.locations  l ON l.location_id = w.location_id
JOIN   hr.countries co ON co.country_id = l.country_id
JOIN   hr.regions    r ON r.region_id   = co.region_id
WHERE  r.region_id = 20;

ALTER TABLE oe_us.warehouses_us ADD CONSTRAINT pk_warehouses_us PRIMARY KEY (warehouse_id);
-- -------------------------------------------------------
-- Fragment INVENTORIES_US : stocks des entrepôts américains
-- -------------------------------------------------------
CREATE TABLE oe_us.inventories_us AS
SELECT i.*
FROM   oe.inventories i
WHERE  i.warehouse_id IN (
    SELECT w.warehouse_id
    FROM   oe.warehouses w
    JOIN   hr.locations  l ON l.location_id = w.location_id
    JOIN   hr.countries co ON co.country_id = l.country_id
    JOIN   hr.regions    r ON r.region_id   = co.region_id
    WHERE  r.region_id = 20
);

ALTER TABLE oe_us.inventories_us
    ADD CONSTRAINT pk_inventories_us PRIMARY KEY (product_id, warehouse_id);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('OE_US');
END;
/

-- =============================================================================
-- SECTION 2 : FRAGMENT OE_EU DANS PDB2 (Europe - region_id IN (10, 50))
-- =============================================================================

CONNECT oe_eu/Welcome1@pdb2

-- Nettoyage idempotent PDB2
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('CUSTOMERS_EU','ORDERS_EU','ORDER_ITEMS_EU',
                                 'WAREHOUSES_EU','INVENTORIES_EU')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE oe_eu.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Fragment CUSTOMERS_EU : clients européens via DB Link
-- NOTE : on utilise OE.V_CUSTOMERS_FLAT@link_pdb1 car Oracle lève ORA-22804
--        lors de l'accès à un type objet (cust_address) via DB Link.
--        La vue V_CUSTOMERS_FLAT (créée dans 00-preparation.sql) aplatit
--        le type objet en colonnes scalaires avant le transit réseau.
--        Les colonnes date_of_birth, marital_status, gender ne sont pas
--        présentes dans V_CUSTOMERS_FLAT (absentes du schéma OE standard) ;
--        elles sont omises ici pour cohérence avec les données disponibles.
-- -------------------------------------------------------
CREATE TABLE oe_eu.customers_eu AS
SELECT
    c2.customer_id,
    c2.cust_first_name,
    c2.cust_last_name,
    c2.credit_limit,
    c2.cust_email,
    c2.street_address,
    c2.postal_code,
    c2.city,
    c2.state_province,
    c2.country_id,
    c2.account_mgr_id,
    c2.income_level,
    c2.date_of_birth,
    c2.marital_status,
    c2.gender
FROM oe.v_customers_flat@link_pdb1 c2
-- Filtrage région EU via jointure sur les tables de référence
JOIN hr.countries@link_pdb1 co ON co.country_id = c2.country_id
JOIN hr.regions@link_pdb1    r ON r.region_id = co.region_id
WHERE r.region_id IN (10, 50);

ALTER TABLE oe_eu.customers_eu ADD CONSTRAINT pk_customers_eu PRIMARY KEY (customer_id);
CREATE INDEX oe_eu.idx_cust_eu_country ON oe_eu.customers_eu (country_id);
-- -------------------------------------------------------
-- Fragment ORDERS_EU
-- -------------------------------------------------------
CREATE TABLE oe_eu.orders_eu AS
SELECT *
FROM   oe.orders@link_pdb1
WHERE  customer_id IN (SELECT customer_id FROM oe_eu.customers_eu);

ALTER TABLE oe_eu.orders_eu ADD CONSTRAINT pk_orders_eu PRIMARY KEY (order_id);
CREATE INDEX oe_eu.idx_orders_eu_cust ON oe_eu.orders_eu (customer_id);
CREATE INDEX oe_eu.idx_orders_eu_date ON oe_eu.orders_eu (order_date);
-- -------------------------------------------------------
-- Fragment ORDER_ITEMS_EU
-- -------------------------------------------------------
CREATE TABLE oe_eu.order_items_eu AS
SELECT *
FROM   oe.order_items@link_pdb1
WHERE  order_id IN (SELECT order_id FROM oe_eu.orders_eu);

ALTER TABLE oe_eu.order_items_eu
    ADD CONSTRAINT pk_order_items_eu PRIMARY KEY (order_id, line_item_id);
CREATE INDEX oe_eu.idx_oi_eu_prod ON oe_eu.order_items_eu (product_id);
-- -------------------------------------------------------
-- Fragment WAREHOUSES_EU
-- -------------------------------------------------------
CREATE TABLE oe_eu.warehouses_eu AS
SELECT w.warehouse_id, w.warehouse_name, w.location_id, w.warehouse_spec
FROM   oe.warehouses@link_pdb1  w
JOIN   hr.locations@link_pdb1   l  ON l.location_id = w.location_id
JOIN   hr.countries@link_pdb1   co ON co.country_id = l.country_id
JOIN   hr.regions@link_pdb1     r  ON r.region_id   = co.region_id
WHERE  r.region_id IN (10, 50);

ALTER TABLE oe_eu.warehouses_eu ADD CONSTRAINT pk_warehouses_eu PRIMARY KEY (warehouse_id);
-- -------------------------------------------------------
-- Fragment INVENTORIES_EU
-- -------------------------------------------------------
CREATE TABLE oe_eu.inventories_eu AS
SELECT *
FROM   oe.inventories@link_pdb1
WHERE  warehouse_id IN (SELECT warehouse_id FROM oe_eu.warehouses_eu);

ALTER TABLE oe_eu.inventories_eu
    ADD CONSTRAINT pk_inventories_eu PRIMARY KEY (product_id, warehouse_id);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('OE_EU');
END;
/

-- =============================================================================
-- SECTION 3 : FRAGMENT OE_AS DANS PDB3 (Asie-Pacifique - region_id = 30)
-- =============================================================================

CONNECT oe_as/Welcome1@pdb3

-- Nettoyage idempotent PDB3
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('CUSTOMERS_AS','ORDERS_AS','ORDER_ITEMS_AS',
                                 'WAREHOUSES_AS','INVENTORIES_AS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE oe_as.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Fragment CUSTOMERS_AS : clients asiatiques via DB Link
-- NOTE : on utilise OE.V_CUSTOMERS_FLAT@link_pdb1 pour éviter ORA-22804
--        (type objet cust_address non sérialisable via DB Link).
-- -------------------------------------------------------
CREATE TABLE oe_as.customers_as AS
SELECT
    c2.customer_id,
    c2.cust_first_name,
    c2.cust_last_name,
    c2.credit_limit,
    c2.cust_email,
    c2.street_address,
    c2.postal_code,
    c2.city,
    c2.state_province,
    c2.country_id,
    c2.account_mgr_id,
    c2.income_level,
    c2.date_of_birth,
    c2.marital_status,
    c2.gender
FROM oe.v_customers_flat@link_pdb1 c2
JOIN hr.countries@link_pdb1 co ON co.country_id = c2.country_id
JOIN hr.regions@link_pdb1    r ON r.region_id = co.region_id
WHERE r.region_id = 30;

ALTER TABLE oe_as.customers_as ADD CONSTRAINT pk_customers_as PRIMARY KEY (customer_id);
CREATE INDEX oe_as.idx_cust_as_country ON oe_as.customers_as (country_id);
-- -------------------------------------------------------
-- Fragment ORDERS_AS
-- -------------------------------------------------------
CREATE TABLE oe_as.orders_as AS
SELECT *
FROM   oe.orders@link_pdb1
WHERE  customer_id IN (SELECT customer_id FROM oe_as.customers_as);

ALTER TABLE oe_as.orders_as ADD CONSTRAINT pk_orders_as PRIMARY KEY (order_id);
CREATE INDEX oe_as.idx_orders_as_cust ON oe_as.orders_as (customer_id);
CREATE INDEX oe_as.idx_orders_as_date ON oe_as.orders_as (order_date);
-- -------------------------------------------------------
-- Fragment ORDER_ITEMS_AS
-- -------------------------------------------------------
CREATE TABLE oe_as.order_items_as AS
SELECT *
FROM   oe.order_items@link_pdb1
WHERE  order_id IN (SELECT order_id FROM oe_as.orders_as);

ALTER TABLE oe_as.order_items_as
    ADD CONSTRAINT pk_order_items_as PRIMARY KEY (order_id, line_item_id);
CREATE INDEX oe_as.idx_oi_as_prod ON oe_as.order_items_as (product_id);
-- -------------------------------------------------------
-- Fragment WAREHOUSES_AS
-- -------------------------------------------------------
CREATE TABLE oe_as.warehouses_as AS
SELECT w.warehouse_id, w.warehouse_name, w.location_id, w.warehouse_spec
FROM   oe.warehouses@link_pdb1  w
JOIN   hr.locations@link_pdb1   l  ON l.location_id = w.location_id
JOIN   hr.countries@link_pdb1   co ON co.country_id = l.country_id
JOIN   hr.regions@link_pdb1     r  ON r.region_id   = co.region_id
WHERE  r.region_id = 30;

ALTER TABLE oe_as.warehouses_as ADD CONSTRAINT pk_warehouses_as PRIMARY KEY (warehouse_id);
-- -------------------------------------------------------
-- Fragment INVENTORIES_AS
-- -------------------------------------------------------
CREATE TABLE oe_as.inventories_as AS
SELECT *
FROM   oe.inventories@link_pdb1
WHERE  warehouse_id IN (SELECT warehouse_id FROM oe_as.warehouses_as);

ALTER TABLE oe_as.inventories_as
    ADD CONSTRAINT pk_inventories_as PRIMARY KEY (product_id, warehouse_id);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('OE_AS');
END;
/

-- =============================================================================
-- SECTION 4 : VERIFICATION DE LA FRAGMENTATION OE
-- =============================================================================

CONNECT oe_us/Welcome1@pdb1

-- Vérifier cohérence : total des fragments = total source
SELECT 'Source OE.CUSTOMERS'  AS fragment, COUNT(*) AS nb FROM oe.customers
UNION ALL
SELECT 'Fragment US',  COUNT(*) FROM oe_us.customers_us
UNION ALL
SELECT 'Fragment EU',  COUNT(*) FROM oe_eu.customers_eu@link_pdb2
UNION ALL
SELECT 'Fragment AS',  COUNT(*) FROM oe_as.customers_as@link_pdb3;
-- Vérifier cohérence des commandes
SELECT 'Source OE.ORDERS'  AS fragment, COUNT(*) AS nb FROM oe.orders
UNION ALL
SELECT 'Fragment US Orders',  COUNT(*) FROM oe_us.orders_us
UNION ALL
SELECT 'Fragment EU Orders',  COUNT(*) FROM oe_eu.orders_eu@link_pdb2
UNION ALL
SELECT 'Fragment AS Orders',  COUNT(*) FROM oe_as.orders_as@link_pdb3;

SELECT 'FRAGMENTATION OE TERMINEE - Vérifiez les comptages ci-dessus' AS statut FROM dual;

-- =============================================================================
-- SECTION 5 : GRANTS CROISES POUR CONSOLIDATION (WITH GRANT OPTION)
-- oe_ct (consolidateur) doit pouvoir grant SELECT sur les fragments aux vues globales
-- =============================================================================
CONNECT oe_us/Welcome1@pdb1
GRANT SELECT ON oe_us.customers_us    TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe_us.orders_us       TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe_us.order_items_us  TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe_us.warehouses_us   TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe_us.inventories_us  TO oe_ct WITH GRANT OPTION;

-- EU/AS fragments accessed via DB Link (link_pdb2/link_pdb3) with system credentials
-- No need for local GRANT WITH GRANT OPTION on PDB2/PDB3 - link connects as SYSTEM
