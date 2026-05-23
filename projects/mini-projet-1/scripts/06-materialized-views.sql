-- =============================================================================
-- SCRIPT 06 - VUES MATÉRIALISÉES ET PLANIFICATION DU RAFRAÎCHISSEMENT
-- =============================================================================
-- Description : Ce script crée des vues matérialisées (MV) dans PDB1 pour
--               précalculer les agrégats métier les plus fréquents et réduire
--               la latence des requêtes analytiques sur les données consolidées.
--
--   Vues matérialisées créées (schéma DW_CENTRAL) :
--     MV_SALES_BY_REGION      — CA et nb commandes par région
--     MV_SALES_BY_PRODUCT     — CA et nb commandes par produit
--     MV_SALES_BY_MONTH       — CA mensuel global
--     MV_SALES_BY_REGION_MONTH — CA par région et par mois
--     MV_TOP_PRODUCTS         — top 10 produits par CA
--     MV_TOP_CUSTOMERS        — top 10 clients par CA
--
--   Rafraîchissement : COMPLETE toutes les 5 minutes via DBMS_SCHEDULER
--
-- Exécution   : SYSDBA dans PDB1 (ou DW_CENTRAL/Welcome1@pdb1)
-- Prérequis   : Scripts 00 à 05 exécutés
-- =============================================================================

CONNECT DW_CENTRAL/Welcome1@pdb1

-- =============================================================================
-- SECTION 1 : Nettoyage des MV existantes
-- =============================================================================
BEGIN EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_REGION';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_PRODUCT';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_MONTH';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_REGION_MONTH';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW DW_CENTRAL.MV_TOP_PRODUCTS';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW DW_CENTRAL.MV_TOP_CUSTOMERS';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF; END;
/

-- =============================================================================
-- SECTION 2 : MV_SALES_BY_REGION — Chiffre d'affaires par région
-- =============================================================================
CREATE MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_REGION
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    r.REGION_ID,
    r.REGION_NAME,
    COUNT(DISTINCT o.ORDER_ID)   AS NB_COMMANDES,
    COUNT(DISTINCT o.CUSTOMER_ID) AS NB_CLIENTS_ACTIFS,
    SUM(o.ORDER_TOTAL)           AS CHIFFRE_AFFAIRES,
    AVG(o.ORDER_TOTAL)           AS PANIER_MOYEN,
    MIN(o.ORDER_DATE)            AS PREMIERE_COMMANDE,
    MAX(o.ORDER_DATE)            AS DERNIERE_COMMANDE
FROM DW_CENTRAL.GLOBAL_ORDERS o
JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
JOIN HR.COUNTRIES co               ON c.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                  ON co.REGION_ID   = r.REGION_ID
GROUP BY r.REGION_ID, r.REGION_NAME;

-- =============================================================================
-- SECTION 3 : MV_SALES_BY_PRODUCT — Chiffre d'affaires par produit
-- =============================================================================
CREATE MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_PRODUCT
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    pi.PRODUCT_ID,
    pi.PRODUCT_NAME,
    pi.CATEGORY_ID,
    COUNT(DISTINCT oi.ORDER_ID)  AS NB_COMMANDES,
    SUM(oi.QUANTITY)             AS QTE_VENDUE,
    SUM(oi.UNIT_PRICE * oi.QUANTITY) AS CHIFFRE_AFFAIRES,
    AVG(oi.UNIT_PRICE)           AS PRIX_MOYEN
FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS oi
JOIN OE.PRODUCT_INFORMATION pi ON oi.PRODUCT_ID = pi.PRODUCT_ID
GROUP BY pi.PRODUCT_ID, pi.PRODUCT_NAME, pi.CATEGORY_ID;

-- =============================================================================
-- SECTION 4 : MV_SALES_BY_MONTH — Évolution mensuelle du CA global
-- =============================================================================
CREATE MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_MONTH
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    TRUNC(o.ORDER_DATE, 'MM')    AS MOIS,
    TO_CHAR(o.ORDER_DATE, 'YYYY') AS ANNEE,
    TO_CHAR(o.ORDER_DATE, 'MM')  AS NUMERO_MOIS,
    COUNT(o.ORDER_ID)            AS NB_COMMANDES,
    COUNT(DISTINCT o.CUSTOMER_ID) AS NB_CLIENTS_ACTIFS,
    SUM(o.ORDER_TOTAL)           AS CHIFFRE_AFFAIRES,
    AVG(o.ORDER_TOTAL)           AS PANIER_MOYEN
FROM DW_CENTRAL.GLOBAL_ORDERS o
GROUP BY TRUNC(o.ORDER_DATE, 'MM'),
         TO_CHAR(o.ORDER_DATE, 'YYYY'),
         TO_CHAR(o.ORDER_DATE, 'MM');

-- =============================================================================
-- SECTION 5 : MV_SALES_BY_REGION_MONTH — CA par région et par mois
-- =============================================================================
CREATE MATERIALIZED VIEW DW_CENTRAL.MV_SALES_BY_REGION_MONTH
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    r.REGION_ID,
    r.REGION_NAME,
    TRUNC(o.ORDER_DATE, 'MM')    AS MOIS,
    TO_CHAR(o.ORDER_DATE, 'YYYY') AS ANNEE,
    TO_CHAR(o.ORDER_DATE, 'Q')   AS TRIMESTRE,
    COUNT(o.ORDER_ID)            AS NB_COMMANDES,
    SUM(o.ORDER_TOTAL)           AS CHIFFRE_AFFAIRES
FROM DW_CENTRAL.GLOBAL_ORDERS o
JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
JOIN HR.COUNTRIES co               ON c.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                  ON co.REGION_ID   = r.REGION_ID
GROUP BY
    r.REGION_ID, r.REGION_NAME,
    TRUNC(o.ORDER_DATE, 'MM'),
    TO_CHAR(o.ORDER_DATE, 'YYYY'),
    TO_CHAR(o.ORDER_DATE, 'Q');

-- =============================================================================
-- SECTION 6 : MV_TOP_PRODUCTS — Top 10 produits par CA
-- =============================================================================
CREATE MATERIALIZED VIEW DW_CENTRAL.MV_TOP_PRODUCTS
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT *
FROM (
    SELECT
        pi.PRODUCT_ID,
        pi.PRODUCT_NAME,
        pi.CATEGORY_ID,
        SUM(oi.UNIT_PRICE * oi.QUANTITY) AS CHIFFRE_AFFAIRES,
        SUM(oi.QUANTITY)                 AS QTE_VENDUE,
        RANK() OVER (ORDER BY SUM(oi.UNIT_PRICE * oi.QUANTITY) DESC) AS RANG
    FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS oi
    JOIN OE.PRODUCT_INFORMATION pi ON oi.PRODUCT_ID = pi.PRODUCT_ID
    GROUP BY pi.PRODUCT_ID, pi.PRODUCT_NAME, pi.CATEGORY_ID
)
WHERE RANG <= 10;

-- =============================================================================
-- SECTION 7 : MV_TOP_CUSTOMERS — Top 10 clients par CA
-- =============================================================================
CREATE MATERIALIZED VIEW DW_CENTRAL.MV_TOP_CUSTOMERS
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT *
FROM (
    SELECT
        c.CUSTOMER_ID,
        c.CUST_FIRST_NAME || ' ' || c.CUST_LAST_NAME AS NOM_CLIENT,
        c.CUST_EMAIL,
        c.COUNTRY_ID,
        c.REGION_CODE,
        COUNT(o.ORDER_ID)   AS NB_COMMANDES,
        SUM(o.ORDER_TOTAL)  AS CA_TOTAL,
        RANK() OVER (ORDER BY SUM(o.ORDER_TOTAL) DESC) AS RANG
    FROM DW_CENTRAL.GLOBAL_CUSTOMERS c
    JOIN DW_CENTRAL.GLOBAL_ORDERS o ON c.CUSTOMER_ID = o.CUSTOMER_ID
    GROUP BY
        c.CUSTOMER_ID,
        c.CUST_FIRST_NAME || ' ' || c.CUST_LAST_NAME,
        c.CUST_EMAIL,
        c.COUNTRY_ID,
        c.REGION_CODE
)
WHERE RANG <= 10;

-- =============================================================================
-- SECTION 8 : DBMS_SCHEDULER — Rafraîchissement toutes les 5 minutes
-- =============================================================================
BEGIN
    DBMS_SCHEDULER.DROP_JOB(job_name => 'DW_CENTRAL.JOB_REFRESH_ALL_MVS', force => TRUE);
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -27475 THEN RAISE; END IF;
END;
/

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'DW_CENTRAL.JOB_REFRESH_ALL_MVS',
        job_type        => 'PLSQL_BLOCK',
        job_action      => '
BEGIN
    -- Rafraîchissement dans l''ordre logique (données de base d''abord)
    DBMS_MVIEW.REFRESH(''DW_CENTRAL.MV_SALES_BY_REGION'',       method => ''C'');
    DBMS_MVIEW.REFRESH(''DW_CENTRAL.MV_SALES_BY_PRODUCT'',      method => ''C'');
    DBMS_MVIEW.REFRESH(''DW_CENTRAL.MV_SALES_BY_MONTH'',        method => ''C'');
    DBMS_MVIEW.REFRESH(''DW_CENTRAL.MV_SALES_BY_REGION_MONTH'', method => ''C'');
    DBMS_MVIEW.REFRESH(''DW_CENTRAL.MV_TOP_PRODUCTS'',          method => ''C'');
    DBMS_MVIEW.REFRESH(''DW_CENTRAL.MV_TOP_CUSTOMERS'',         method => ''C'');
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        -- Journalisation des erreurs sans bloquer les autres refreshes
        DBMS_OUTPUT.PUT_LINE(''ERREUR rafraîchissement MV : '' || SQLERRM);
        ROLLBACK;
END;
        ',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY; INTERVAL=5',   -- Toutes les 5 minutes
        end_date        => NULL,                            -- Pas de date de fin
        enabled         => TRUE,
        comments        => 'Rafraîchissement automatique toutes les 5 min des MV DW_CENTRAL'
    );
END;
/

SELECT JOB_NAME, JOB_TYPE, STATE, REPEAT_INTERVAL, LAST_START_DATE, NEXT_RUN_DATE
FROM USER_SCHEDULER_JOBS
WHERE JOB_NAME = 'JOB_REFRESH_ALL_MVS';

SELECT 'MV_SALES_BY_REGION'       AS mv_name, COUNT(*) AS nb_lignes FROM DW_CENTRAL.MV_SALES_BY_REGION       UNION ALL
SELECT 'MV_SALES_BY_PRODUCT'      AS mv_name, COUNT(*) AS nb_lignes FROM DW_CENTRAL.MV_SALES_BY_PRODUCT      UNION ALL
SELECT 'MV_SALES_BY_MONTH'        AS mv_name, COUNT(*) AS nb_lignes FROM DW_CENTRAL.MV_SALES_BY_MONTH        UNION ALL
SELECT 'MV_SALES_BY_REGION_MONTH' AS mv_name, COUNT(*) AS nb_lignes FROM DW_CENTRAL.MV_SALES_BY_REGION_MONTH UNION ALL
SELECT 'MV_TOP_PRODUCTS'          AS mv_name, COUNT(*) AS nb_lignes FROM DW_CENTRAL.MV_TOP_PRODUCTS          UNION ALL
SELECT 'MV_TOP_CUSTOMERS'         AS mv_name, COUNT(*) AS nb_lignes FROM DW_CENTRAL.MV_TOP_CUSTOMERS;

COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 06
-- =============================================================================
