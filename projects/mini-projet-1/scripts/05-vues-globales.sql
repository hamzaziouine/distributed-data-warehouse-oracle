-- =============================================================================
-- SCRIPT 05 - VUES GLOBALES DE CONSOLIDATION
-- =============================================================================
-- Description : Ce script crée les vues globales dans PDB1 (schéma DW_CENTRAL).
--               Ces vues unifient via UNION ALL les trois fragments régionaux :
--                 - Fragment US  : tables locales OE_US.*   (PDB1, même instance)
--                 - Fragment EU  : tables distantes OE_EU.* (PDB2 via LNK_PDB2)
--                 - Fragment AS  : tables distantes OE_AS.* (PDB3 via LNK_PDB3)
--
--   Vues créées :
--     DW_CENTRAL.GLOBAL_CUSTOMERS    — tous les clients (colonnes aplaties)
--     DW_CENTRAL.GLOBAL_ORDERS       — toutes les commandes
--     DW_CENTRAL.GLOBAL_ORDER_ITEMS  — toutes les lignes de commande
--     DW_CENTRAL.GLOBAL_WAREHOUSES   — tous les entrepôts
--     DW_CENTRAL.GLOBAL_INVENTORIES  — tous les stocks
--
-- Exécution   : En tant que SYSDBA dans PDB1 (ou DW_CENTRAL/Welcome1@pdb1)
-- Prérequis   : Scripts 00 à 04 exécutés, DB Links LNK_PDB2 et LNK_PDB3 actifs
-- =============================================================================

ALTER SESSION SET CONTAINER = PDB1;

-- Connexion effective : DW_CENTRAL/Welcome1@pdb1

-- =============================================================================
-- VUE 1 : GLOBAL_CUSTOMERS
-- Colonnes aplaties (pas de type objet CUST_ADDRESS_TYP dans les fragments)
-- =============================================================================
CREATE OR REPLACE VIEW DW_CENTRAL.GLOBAL_CUSTOMERS AS
-- Fragment US (local PDB1)
SELECT
    CUSTOMER_ID,
    CUST_FIRST_NAME,
    CUST_LAST_NAME,
    CUST_EMAIL,
    NLS_LANGUAGE,
    NLS_TERRITORY,
    CREDIT_LIMIT,
    STREET_ADDRESS,
    POSTAL_CODE,
    CITY,
    STATE_PROVINCE,
    COUNTRY_ID,
    ACCOUNT_MGR_ID,
    DATE_OF_BIRTH,
    MARITAL_STATUS,
    GENDER,
    INCOME_LEVEL,
    'US' AS REGION_CODE
FROM OE_US.CUSTOMERS_US
UNION ALL
-- Fragment EU (PDB2 via DB Link)
SELECT
    CUSTOMER_ID,
    CUST_FIRST_NAME,
    CUST_LAST_NAME,
    CUST_EMAIL,
    NLS_LANGUAGE,
    NLS_TERRITORY,
    CREDIT_LIMIT,
    STREET_ADDRESS,
    POSTAL_CODE,
    CITY,
    STATE_PROVINCE,
    COUNTRY_ID,
    ACCOUNT_MGR_ID,
    DATE_OF_BIRTH,
    MARITAL_STATUS,
    GENDER,
    INCOME_LEVEL,
    'EU' AS REGION_CODE
FROM OE_EU.CUSTOMERS_EU@LNK_PDB2
UNION ALL
-- Fragment AS (PDB3 via DB Link)
SELECT
    CUSTOMER_ID,
    CUST_FIRST_NAME,
    CUST_LAST_NAME,
    CUST_EMAIL,
    NLS_LANGUAGE,
    NLS_TERRITORY,
    CREDIT_LIMIT,
    STREET_ADDRESS,
    POSTAL_CODE,
    CITY,
    STATE_PROVINCE,
    COUNTRY_ID,
    ACCOUNT_MGR_ID,
    DATE_OF_BIRTH,
    MARITAL_STATUS,
    GENDER,
    INCOME_LEVEL,
    'AS' AS REGION_CODE
FROM OE_AS.CUSTOMERS_AS@LNK_PDB3;

-- =============================================================================
-- VUE 2 : GLOBAL_ORDERS
-- =============================================================================
CREATE OR REPLACE VIEW DW_CENTRAL.GLOBAL_ORDERS AS
-- Fragment US
SELECT
    ORDER_ID,
    ORDER_DATE,
    ORDER_MODE,
    CUSTOMER_ID,
    ORDER_STATUS,
    ORDER_TOTAL,
    SALES_REP_ID,
    PROMOTION_ID,
    'US' AS REGION_CODE
FROM OE_US.ORDERS_US
UNION ALL
-- Fragment EU
SELECT
    ORDER_ID,
    ORDER_DATE,
    ORDER_MODE,
    CUSTOMER_ID,
    ORDER_STATUS,
    ORDER_TOTAL,
    SALES_REP_ID,
    PROMOTION_ID,
    'EU' AS REGION_CODE
FROM OE_EU.ORDERS_EU@LNK_PDB2
UNION ALL
-- Fragment AS
SELECT
    ORDER_ID,
    ORDER_DATE,
    ORDER_MODE,
    CUSTOMER_ID,
    ORDER_STATUS,
    ORDER_TOTAL,
    SALES_REP_ID,
    PROMOTION_ID,
    'AS' AS REGION_CODE
FROM OE_AS.ORDERS_AS@LNK_PDB3;

-- =============================================================================
-- VUE 3 : GLOBAL_ORDER_ITEMS
-- =============================================================================
CREATE OR REPLACE VIEW DW_CENTRAL.GLOBAL_ORDER_ITEMS AS
-- Fragment US
SELECT
    ORDER_ID,
    LINE_ITEM_ID,
    PRODUCT_ID,
    UNIT_PRICE,
    QUANTITY,
    'US' AS REGION_CODE
FROM OE_US.ORDER_ITEMS_US
UNION ALL
-- Fragment EU
SELECT
    ORDER_ID,
    LINE_ITEM_ID,
    PRODUCT_ID,
    UNIT_PRICE,
    QUANTITY,
    'EU' AS REGION_CODE
FROM OE_EU.ORDER_ITEMS_EU@LNK_PDB2
UNION ALL
-- Fragment AS
SELECT
    ORDER_ID,
    LINE_ITEM_ID,
    PRODUCT_ID,
    UNIT_PRICE,
    QUANTITY,
    'AS' AS REGION_CODE
FROM OE_AS.ORDER_ITEMS_AS@LNK_PDB3;

-- =============================================================================
-- VUE 4 : GLOBAL_WAREHOUSES
-- =============================================================================
CREATE OR REPLACE VIEW DW_CENTRAL.GLOBAL_WAREHOUSES AS
-- Fragment US
SELECT
    WAREHOUSE_ID,
    WAREHOUSE_NAME,
    LOCATION_ID,
    'US' AS REGION_CODE
FROM OE_US.WAREHOUSES_US
UNION ALL
-- Fragment EU
SELECT
    WAREHOUSE_ID,
    WAREHOUSE_NAME,
    LOCATION_ID,
    'EU' AS REGION_CODE
FROM OE_EU.WAREHOUSES_EU@LNK_PDB2
UNION ALL
-- Fragment AS
SELECT
    WAREHOUSE_ID,
    WAREHOUSE_NAME,
    LOCATION_ID,
    'AS' AS REGION_CODE
FROM OE_AS.WAREHOUSES_AS@LNK_PDB3;

-- =============================================================================
-- VUE 5 : GLOBAL_INVENTORIES
-- =============================================================================
CREATE OR REPLACE VIEW DW_CENTRAL.GLOBAL_INVENTORIES AS
-- Fragment US
SELECT
    PRODUCT_ID,
    WAREHOUSE_ID,
    QUANTITY_ON_HAND,
    'US' AS REGION_CODE
FROM OE_US.INVENTORIES_US
UNION ALL
-- Fragment EU
SELECT
    PRODUCT_ID,
    WAREHOUSE_ID,
    QUANTITY_ON_HAND,
    'EU' AS REGION_CODE
FROM OE_EU.INVENTORIES_EU@LNK_PDB2
UNION ALL
-- Fragment AS
SELECT
    PRODUCT_ID,
    WAREHOUSE_ID,
    QUANTITY_ON_HAND,
    'AS' AS REGION_CODE
FROM OE_AS.INVENTORIES_AS@LNK_PDB3;

-- =============================================================================
-- VÉRIFICATION DES VUES GLOBALES
-- =============================================================================
SELECT 'GLOBAL_CUSTOMERS'   AS vue_globale, COUNT(*) AS nb_lignes FROM DW_CENTRAL.GLOBAL_CUSTOMERS   UNION ALL
SELECT 'GLOBAL_ORDERS'      AS vue_globale, COUNT(*) AS nb_lignes FROM DW_CENTRAL.GLOBAL_ORDERS       UNION ALL
SELECT 'GLOBAL_ORDER_ITEMS' AS vue_globale, COUNT(*) AS nb_lignes FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS  UNION ALL
SELECT 'GLOBAL_WAREHOUSES'  AS vue_globale, COUNT(*) AS nb_lignes FROM DW_CENTRAL.GLOBAL_WAREHOUSES   UNION ALL
SELECT 'GLOBAL_INVENTORIES' AS vue_globale, COUNT(*) AS nb_lignes FROM DW_CENTRAL.GLOBAL_INVENTORIES;

SELECT REGION_CODE, COUNT(*) AS nb_clients
FROM DW_CENTRAL.GLOBAL_CUSTOMERS
GROUP BY REGION_CODE
ORDER BY REGION_CODE;

SELECT REGION_CODE, COUNT(*) AS nb_commandes, SUM(ORDER_TOTAL) AS ca_total
FROM DW_CENTRAL.GLOBAL_ORDERS
GROUP BY REGION_CODE
ORDER BY REGION_CODE;

COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 05
-- =============================================================================
