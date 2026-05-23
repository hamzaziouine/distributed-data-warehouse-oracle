-- =============================================================================
-- SCRIPT 07 - INDICATEURS KPI ET VUES ANALYTIQUES
-- =============================================================================
-- Description : Ce script crée les vues analytiques (KPIs) exposées à la
--               direction commerciale internationale. Ces vues s'appuient sur
--               les vues globales et les vues matérialisées du schéma DW_CENTRAL.
--
--   KPIs créés :
--     V_KPI_CA_PAR_REGION         — Chiffre d'affaires par région
--     V_KPI_CA_PAR_PRODUIT        — CA par produit (top produits)
--     V_KPI_CA_PAR_PERIODE        — CA mensuel et trimestriel
--     V_KPI_NB_COMMANDES_REGION   — Nombre de commandes par région
--     V_KPI_TOP10_PRODUITS        — Top 10 produits par CA
--     V_KPI_TOP10_CLIENTS         — Top 10 clients par CA
--     V_KPI_EVOLUTION_MENSUELLE   — Évolution mensuelle avec variation N-1
--     V_KPI_PANIER_MOYEN_REGION   — Panier moyen par région
--     V_KPI_STOCK_PAR_REGION      — Niveau de stock par région
--
-- NOTE : Les vues ne doivent pas contenir de clause ORDER BY.
--        Appliquer ORDER BY dans la requête appelante.
--
-- Exécution   : SYSDBA dans PDB1 (ou DW_CENTRAL/Welcome1@pdb1)
-- Prérequis   : Scripts 00 à 06 exécutés
-- =============================================================================

ALTER SESSION SET CONTAINER = PDB1;

-- Connexion effective : DW_CENTRAL/Welcome1@pdb1

-- =============================================================================
-- KPI 1 : Chiffre d'affaires par région
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_CA_PAR_REGION AS
SELECT
    r.REGION_ID,
    r.REGION_NAME                        AS REGION,
    COUNT(DISTINCT o.ORDER_ID)           AS NB_COMMANDES,
    COUNT(DISTINCT o.CUSTOMER_ID)        AS NB_CLIENTS_ACTIFS,
    ROUND(SUM(o.ORDER_TOTAL), 2)         AS CHIFFRE_AFFAIRES,
    ROUND(AVG(o.ORDER_TOTAL), 2)         AS PANIER_MOYEN,
    ROUND(SUM(o.ORDER_TOTAL) * 100.0 /
        NULLIF(SUM(SUM(o.ORDER_TOTAL)) OVER (), 0), 2) AS PCT_CA_GLOBAL
FROM DW_CENTRAL.GLOBAL_ORDERS o
JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
JOIN HR.COUNTRIES co               ON c.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                  ON co.REGION_ID   = r.REGION_ID
GROUP BY r.REGION_ID, r.REGION_NAME;


-- =============================================================================
-- KPI 2 : Chiffre d'affaires par produit
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_CA_PAR_PRODUIT AS
SELECT
    pi.PRODUCT_ID,
    pi.PRODUCT_NAME                          AS PRODUIT,
    pi.CATEGORY_ID,
    COUNT(DISTINCT oi.ORDER_ID)              AS NB_COMMANDES,
    SUM(oi.QUANTITY)                         AS QTE_TOTALE_VENDUE,
    ROUND(SUM(oi.UNIT_PRICE * oi.QUANTITY), 2) AS CHIFFRE_AFFAIRES,
    ROUND(AVG(oi.UNIT_PRICE), 2)             AS PRIX_MOYEN_VENTE,
    RANK() OVER (ORDER BY SUM(oi.UNIT_PRICE * oi.QUANTITY) DESC) AS RANG_CA
FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS oi
JOIN OE.PRODUCT_INFORMATION pi ON oi.PRODUCT_ID = pi.PRODUCT_ID
GROUP BY pi.PRODUCT_ID, pi.PRODUCT_NAME, pi.CATEGORY_ID;


-- =============================================================================
-- KPI 3 : Chiffre d'affaires par période (mois et trimestre)
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_CA_PAR_PERIODE AS
SELECT
    TO_CHAR(o.ORDER_DATE, 'YYYY')        AS ANNEE,
    TO_CHAR(o.ORDER_DATE, 'Q')           AS TRIMESTRE,
    TO_CHAR(o.ORDER_DATE, 'MM')          AS MOIS_NUM,
    TO_CHAR(o.ORDER_DATE, 'MON', 'NLS_DATE_LANGUAGE=FRENCH') AS MOIS_NOM,
    TRUNC(o.ORDER_DATE, 'MM')            AS DEBUT_MOIS,
    COUNT(o.ORDER_ID)                    AS NB_COMMANDES,
    COUNT(DISTINCT o.CUSTOMER_ID)        AS NB_CLIENTS_ACTIFS,
    ROUND(SUM(o.ORDER_TOTAL), 2)         AS CA_MENSUEL,
    ROUND(AVG(o.ORDER_TOTAL), 2)         AS PANIER_MOYEN
FROM DW_CENTRAL.GLOBAL_ORDERS o
GROUP BY
    TO_CHAR(o.ORDER_DATE, 'YYYY'),
    TO_CHAR(o.ORDER_DATE, 'Q'),
    TO_CHAR(o.ORDER_DATE, 'MM'),
    TO_CHAR(o.ORDER_DATE, 'MON', 'NLS_DATE_LANGUAGE=FRENCH'),
    TRUNC(o.ORDER_DATE, 'MM');


-- =============================================================================
-- KPI 4 : Nombre de commandes par région et statut
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_NB_COMMANDES_REGION AS
SELECT
    r.REGION_NAME                     AS REGION,
    o.ORDER_STATUS,
    CASE o.ORDER_STATUS
        WHEN 0 THEN 'En attente'
        WHEN 1 THEN 'En cours de traitement'
        WHEN 2 THEN 'En attente de validation'
        WHEN 3 THEN 'Créée'
        WHEN 4 THEN 'Expédiée'
        WHEN 5 THEN 'Livraison partielle'
        WHEN 6 THEN 'Annulée'
        WHEN 7 THEN 'En retour'
        WHEN 8 THEN 'Fermée'
        WHEN 9 THEN 'Non disponible'
        ELSE 'Inconnu'
    END                               AS STATUT_LIBELLE,
    COUNT(o.ORDER_ID)                 AS NB_COMMANDES,
    ROUND(SUM(o.ORDER_TOTAL), 2)      AS CA_ASSOCIE
FROM DW_CENTRAL.GLOBAL_ORDERS o
JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
JOIN HR.COUNTRIES co               ON c.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                  ON co.REGION_ID   = r.REGION_ID
GROUP BY r.REGION_NAME, o.ORDER_STATUS;


-- =============================================================================
-- KPI 5 : Top 10 produits par chiffre d'affaires
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_TOP10_PRODUITS AS
SELECT
    RANG_CA                              AS RANG,
    PRODUCT_ID,
    PRODUIT,
    CATEGORY_ID,
    NB_COMMANDES,
    QTE_TOTALE_VENDUE,
    CHIFFRE_AFFAIRES,
    PRIX_MOYEN_VENTE
FROM DW_CENTRAL.V_KPI_CA_PAR_PRODUIT
WHERE RANG_CA <= 10;


-- =============================================================================
-- KPI 6 : Top 10 clients par chiffre d'affaires total
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_TOP10_CLIENTS AS
SELECT
    CUSTOMER_ID,
    NOM_CLIENT,
    CUST_EMAIL,
    CITY,
    COUNTRY_NAME,
    REGION,
    NB_COMMANDES,
    CA_TOTAL,
    PANIER_MOYEN,
    RANG
FROM (
    SELECT
        c.CUSTOMER_ID,
        c.CUST_FIRST_NAME || ' ' || c.CUST_LAST_NAME AS NOM_CLIENT,
        c.CUST_EMAIL,
        c.CITY,
        co.COUNTRY_NAME,
        r.REGION_NAME                         AS REGION,
        COUNT(o.ORDER_ID)                     AS NB_COMMANDES,
        ROUND(SUM(o.ORDER_TOTAL), 2)          AS CA_TOTAL,
        ROUND(AVG(o.ORDER_TOTAL), 2)          AS PANIER_MOYEN,
        RANK() OVER (ORDER BY SUM(o.ORDER_TOTAL) DESC) AS RANG
    FROM DW_CENTRAL.GLOBAL_CUSTOMERS c
    JOIN DW_CENTRAL.GLOBAL_ORDERS o  ON c.CUSTOMER_ID = o.CUSTOMER_ID
    JOIN HR.COUNTRIES co             ON c.COUNTRY_ID   = co.COUNTRY_ID
    JOIN HR.REGIONS r                ON co.REGION_ID   = r.REGION_ID
    GROUP BY
        c.CUSTOMER_ID,
        c.CUST_FIRST_NAME || ' ' || c.CUST_LAST_NAME,
        c.CUST_EMAIL,
        c.CITY,
        co.COUNTRY_NAME,
        r.REGION_NAME
)
WHERE RANG <= 10;


-- =============================================================================
-- KPI 7 : Évolution mensuelle des ventes avec variation M-1
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_EVOLUTION_MENSUELLE AS
SELECT
    DEBUT_MOIS,
    ANNEE,
    TRIMESTRE,
    MOIS_NUM,
    MOIS_NOM,
    NB_COMMANDES,
    NB_CLIENTS_ACTIFS,
    CA_MENSUEL,
    PANIER_MOYEN,
    -- CA du mois précédent via LAG
    LAG(CA_MENSUEL, 1) OVER (ORDER BY DEBUT_MOIS)  AS CA_MOIS_PRECEDENT,
    -- Variation absolue
    CA_MENSUEL - LAG(CA_MENSUEL, 1) OVER (ORDER BY DEBUT_MOIS) AS VARIATION_ABSOLUE,
    -- Variation en pourcentage
    ROUND(
        (CA_MENSUEL - LAG(CA_MENSUEL, 1) OVER (ORDER BY DEBUT_MOIS)) * 100.0 /
        NULLIF(LAG(CA_MENSUEL, 1) OVER (ORDER BY DEBUT_MOIS), 0),
    2)  AS VARIATION_PCT,
    -- CA cumulé depuis début d'année
    SUM(CA_MENSUEL) OVER (
        PARTITION BY ANNEE
        ORDER BY DEBUT_MOIS
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS CA_CUMULE_ANNEE
FROM DW_CENTRAL.V_KPI_CA_PAR_PERIODE;


-- =============================================================================
-- KPI 8 : Panier moyen par région
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_PANIER_MOYEN_REGION AS
SELECT
    r.REGION_NAME                             AS REGION,
    COUNT(o.ORDER_ID)                         AS NB_COMMANDES,
    ROUND(AVG(o.ORDER_TOTAL), 2)              AS PANIER_MOYEN,
    ROUND(MIN(o.ORDER_TOTAL), 2)              AS PANIER_MIN,
    ROUND(MAX(o.ORDER_TOTAL), 2)              AS PANIER_MAX,
    ROUND(MEDIAN(o.ORDER_TOTAL), 2)           AS PANIER_MEDIAN,
    ROUND(STDDEV(o.ORDER_TOTAL), 2)           AS ECART_TYPE
FROM DW_CENTRAL.GLOBAL_ORDERS o
JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
JOIN HR.COUNTRIES co               ON c.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                  ON co.REGION_ID   = r.REGION_ID
GROUP BY r.REGION_NAME;


-- =============================================================================
-- KPI 9 : Niveau de stock global par région
-- =============================================================================

CREATE OR REPLACE VIEW DW_CENTRAL.V_KPI_STOCK_PAR_REGION AS
SELECT
    r.REGION_NAME                            AS REGION,
    pi.PRODUCT_NAME                          AS PRODUIT,
    pi.PRODUCT_STATUS,
    SUM(i.QUANTITY_ON_HAND)                  AS QTE_STOCK_TOTAL,
    COUNT(DISTINCT i.WAREHOUSE_ID)           AS NB_ENTREPOTS,
    ROUND(AVG(i.QUANTITY_ON_HAND), 0)        AS QTE_MOY_PAR_ENTREPOT
FROM DW_CENTRAL.GLOBAL_INVENTORIES i
JOIN DW_CENTRAL.GLOBAL_WAREHOUSES w ON i.WAREHOUSE_ID = w.WAREHOUSE_ID
JOIN HR.LOCATIONS l                 ON w.LOCATION_ID  = l.LOCATION_ID
JOIN HR.COUNTRIES co                ON l.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                   ON co.REGION_ID   = r.REGION_ID
JOIN OE.PRODUCT_INFORMATION pi      ON i.PRODUCT_ID   = pi.PRODUCT_ID
GROUP BY r.REGION_NAME, pi.PRODUCT_NAME, pi.PRODUCT_STATUS;


-- =============================================================================
-- VÉRIFICATION : Exécution rapide de chaque KPI
-- =============================================================================
SELECT 'V_KPI_CA_PAR_REGION'        AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_CA_PAR_REGION       UNION ALL
SELECT 'V_KPI_CA_PAR_PRODUIT'       AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_CA_PAR_PRODUIT      UNION ALL
SELECT 'V_KPI_CA_PAR_PERIODE'       AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_CA_PAR_PERIODE      UNION ALL
SELECT 'V_KPI_NB_COMMANDES_REGION'  AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_NB_COMMANDES_REGION UNION ALL
SELECT 'V_KPI_TOP10_PRODUITS'       AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_TOP10_PRODUITS      UNION ALL
SELECT 'V_KPI_TOP10_CLIENTS'        AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_TOP10_CLIENTS       UNION ALL
SELECT 'V_KPI_PANIER_MOYEN_REGION'  AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_PANIER_MOYEN_REGION UNION ALL
SELECT 'V_KPI_STOCK_PAR_REGION'     AS kpi, COUNT(*) AS nb FROM DW_CENTRAL.V_KPI_STOCK_PAR_REGION;

SELECT REGION, NB_COMMANDES, CHIFFRE_AFFAIRES, PCT_CA_GLOBAL
FROM DW_CENTRAL.V_KPI_CA_PAR_REGION
ORDER BY CHIFFRE_AFFAIRES DESC;

SELECT RANG, PRODUIT, NB_COMMANDES, CHIFFRE_AFFAIRES
FROM DW_CENTRAL.V_KPI_TOP10_PRODUITS
ORDER BY RANG;

SELECT NOM_CLIENT, REGION, NB_COMMANDES, CA_TOTAL
FROM DW_CENTRAL.V_KPI_TOP10_CLIENTS
ORDER BY RANG;


COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 07
-- =============================================================================
