-- =============================================================================
-- SCRIPT 08 - TESTS DE VALIDATION ET COHÉRENCE DES DONNÉES
-- =============================================================================
-- Description : Ce script exécute une batterie de tests de validation pour
--               vérifier l'intégrité de la fragmentation et de la consolidation.
--
--   Tests réalisés :
--     T01 — Cohérence des volumes : source vs somme des fragments
--     T02 — Cohérence des totaux financiers : SUM(order_total) source vs global
--     T03 — Absence de doublons inter-fragments (IDs uniques)
--     T04 — Couverture régionale : vérifier que chaque région a des données
--     T05 — Intégrité référentielle : orders sans customer, items sans order
--     T06 — Validation des KPIs : cohérence des agrégats
--     T07 — Validation des vues matérialisées vs vues dynamiques
--     T08 — Test des DB Links (accessibilité des PDB distants)
--
-- Résultats attendus : toutes les requêtes ECART doivent retourner 0
-- Exécution   : SYSDBA dans PDB1 (ou DW_CENTRAL/Welcome1@pdb1)
-- Prérequis   : Scripts 00 à 07 exécutés. DW_CENTRAL doit avoir SELECT sur
--               OE.CUSTOMERS, OE.ORDERS, OE.ORDER_ITEMS, OE.WAREHOUSES,
--               OE.INVENTORIES (accordés en fin de script 03).
-- =============================================================================

CONNECT DW_CENTRAL/Welcome1@pdb1

SET SERVEROUTPUT ON SIZE UNLIMITED

-- En-tête du rapport de tests
SELECT '========================================' AS separateur FROM DUAL;
SELECT 'RAPPORT DE VALIDATION — DW_CENTRAL'      AS titre      FROM DUAL;
SELECT 'Date : ' || TO_CHAR(SYSDATE, 'DD/MM/YYYY HH24:MI:SS') AS horodatage FROM DUAL;
SELECT '========================================' AS separateur FROM DUAL;

-- =============================================================================
-- TEST T01 : Cohérence des volumes (COUNT)
-- =============================================================================
SELECT '--- T01 : COHÉRENCE DES VOLUMES ---' AS test FROM DUAL;

-- T01a : Customers — source vs fragments
SELECT
    'T01a - CUSTOMERS' AS test_id,
    src.nb_source,
    frg.nb_fragments,
    src.nb_source - frg.nb_fragments AS ecart,
    CASE WHEN src.nb_source = frg.nb_fragments THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT COUNT(*) AS nb_source FROM OE.CUSTOMERS) src,
    (SELECT COUNT(*) AS nb_fragments FROM DW_CENTRAL.GLOBAL_CUSTOMERS) frg;

-- T01b : Orders — source vs fragments
SELECT
    'T01b - ORDERS' AS test_id,
    src.nb_source,
    frg.nb_fragments,
    src.nb_source - frg.nb_fragments AS ecart,
    CASE WHEN src.nb_source = frg.nb_fragments THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT COUNT(*) AS nb_source FROM OE.ORDERS) src,
    (SELECT COUNT(*) AS nb_fragments FROM DW_CENTRAL.GLOBAL_ORDERS) frg;

-- T01c : Order_Items — source vs fragments
SELECT
    'T01c - ORDER_ITEMS' AS test_id,
    src.nb_source,
    frg.nb_fragments,
    src.nb_source - frg.nb_fragments AS ecart,
    CASE WHEN src.nb_source = frg.nb_fragments THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT COUNT(*) AS nb_source FROM OE.ORDER_ITEMS) src,
    (SELECT COUNT(*) AS nb_fragments FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS) frg;

-- T01d : Warehouses — source vs fragments
SELECT
    'T01d - WAREHOUSES' AS test_id,
    src.nb_source,
    frg.nb_fragments,
    src.nb_source - frg.nb_fragments AS ecart,
    CASE WHEN src.nb_source = frg.nb_fragments THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT COUNT(*) AS nb_source FROM OE.WAREHOUSES) src,
    (SELECT COUNT(*) AS nb_fragments FROM DW_CENTRAL.GLOBAL_WAREHOUSES) frg;

-- T01e : Inventories — source vs fragments
SELECT
    'T01e - INVENTORIES' AS test_id,
    src.nb_source,
    frg.nb_fragments,
    src.nb_source - frg.nb_fragments AS ecart,
    CASE WHEN src.nb_source = frg.nb_fragments THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT COUNT(*) AS nb_source FROM OE.INVENTORIES) src,
    (SELECT COUNT(*) AS nb_fragments FROM DW_CENTRAL.GLOBAL_INVENTORIES) frg;

-- =============================================================================
-- TEST T02 : Cohérence des totaux financiers (SUM)
-- =============================================================================
SELECT '--- T02 : COHÉRENCE DES TOTAUX FINANCIERS ---' AS test FROM DUAL;

-- T02a : SUM(order_total) — source vs global
SELECT
    'T02a - SUM ORDER_TOTAL' AS test_id,
    ROUND(src.total_source, 2)     AS total_source,
    ROUND(frg.total_fragments, 2)  AS total_fragments,
    ROUND(src.total_source - frg.total_fragments, 2) AS ecart,
    CASE WHEN ABS(src.total_source - frg.total_fragments) < 0.01
         THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT SUM(ORDER_TOTAL) AS total_source FROM OE.ORDERS) src,
    (SELECT SUM(ORDER_TOTAL) AS total_fragments FROM DW_CENTRAL.GLOBAL_ORDERS) frg;

-- T02b : Vérifier la répartition par région (total = 100%)
SELECT
    'T02b - RÉPARTITION RÉGIONALE' AS test_id,
    r.REGION_NAME,
    ROUND(SUM(o.ORDER_TOTAL), 2)   AS ca_region,
    ROUND(SUM(o.ORDER_TOTAL) * 100 /
        SUM(SUM(o.ORDER_TOTAL)) OVER (), 2) AS pct_total
FROM DW_CENTRAL.GLOBAL_ORDERS o
JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON o.CUSTOMER_ID = c.CUSTOMER_ID
JOIN HR.COUNTRIES co               ON c.COUNTRY_ID   = co.COUNTRY_ID
JOIN HR.REGIONS r                  ON co.REGION_ID   = r.REGION_ID
GROUP BY r.REGION_NAME
ORDER BY ca_region DESC;

-- =============================================================================
-- TEST T03 : Absence de doublons inter-fragments
-- =============================================================================
SELECT '--- T03 : UNICITÉ DES IDENTIFIANTS ---' AS test FROM DUAL;

-- T03a : Doublons sur CUSTOMER_ID dans global_customers
SELECT
    'T03a - DOUBLONS CUSTOMER_ID' AS test_id,
    COUNT(*) AS nb_doublons,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM (
    SELECT CUSTOMER_ID, COUNT(*) AS cnt
    FROM DW_CENTRAL.GLOBAL_CUSTOMERS
    GROUP BY CUSTOMER_ID
    HAVING COUNT(*) > 1
);

-- T03b : Doublons sur ORDER_ID dans global_orders
SELECT
    'T03b - DOUBLONS ORDER_ID' AS test_id,
    COUNT(*) AS nb_doublons,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM (
    SELECT ORDER_ID, COUNT(*) AS cnt
    FROM DW_CENTRAL.GLOBAL_ORDERS
    GROUP BY ORDER_ID
    HAVING COUNT(*) > 1
);

-- T03c : Doublons sur (ORDER_ID, LINE_ITEM_ID) dans global_order_items
SELECT
    'T03c - DOUBLONS ORDER_ITEMS' AS test_id,
    COUNT(*) AS nb_doublons,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM (
    SELECT ORDER_ID, LINE_ITEM_ID, COUNT(*) AS cnt
    FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS
    GROUP BY ORDER_ID, LINE_ITEM_ID
    HAVING COUNT(*) > 1
);

-- =============================================================================
-- TEST T04 : Couverture régionale (chaque région doit avoir des données)
-- =============================================================================
SELECT '--- T04 : COUVERTURE RÉGIONALE ---' AS test FROM DUAL;

SELECT
    'T04 - PRÉSENCE PAR RÉGION' AS test_id,
    r.REGION_NAME,
    COUNT(DISTINCT c.CUSTOMER_ID) AS nb_clients,
    COUNT(DISTINCT o.ORDER_ID)    AS nb_commandes,
    CASE WHEN COUNT(DISTINCT c.CUSTOMER_ID) > 0
         THEN 'PASS' ELSE 'FAIL - RÉGION VIDE' END AS resultat
FROM HR.REGIONS r
LEFT JOIN HR.COUNTRIES co               ON co.REGION_ID   = r.REGION_ID
LEFT JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON c.COUNTRY_ID   = co.COUNTRY_ID
LEFT JOIN DW_CENTRAL.GLOBAL_ORDERS o    ON o.CUSTOMER_ID  = c.CUSTOMER_ID
GROUP BY r.REGION_NAME
ORDER BY r.REGION_NAME;

-- =============================================================================
-- TEST T05 : Intégrité référentielle inter-fragments
-- =============================================================================
SELECT '--- T05 : INTÉGRITÉ RÉFÉRENTIELLE ---' AS test FROM DUAL;

-- T05a : Commandes sans client correspondant
SELECT
    'T05a - ORPHELINS ORDERS/CUSTOMERS' AS test_id,
    COUNT(*) AS nb_orphelins,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM DW_CENTRAL.GLOBAL_ORDERS o
WHERE NOT EXISTS (
    SELECT 1 FROM DW_CENTRAL.GLOBAL_CUSTOMERS c
    WHERE c.CUSTOMER_ID = o.CUSTOMER_ID
);

-- T05b : Lignes de commande sans commande parente
SELECT
    'T05b - ORPHELINS ITEMS/ORDERS' AS test_id,
    COUNT(*) AS nb_orphelins,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS oi
WHERE NOT EXISTS (
    SELECT 1 FROM DW_CENTRAL.GLOBAL_ORDERS o
    WHERE o.ORDER_ID = oi.ORDER_ID
);

-- T05c : Lignes de commande référençant un produit inexistant
SELECT
    'T05c - PRODUITS INVALIDES DANS ITEMS' AS test_id,
    COUNT(*) AS nb_invalides,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS oi
WHERE NOT EXISTS (
    SELECT 1 FROM OE.PRODUCT_INFORMATION pi
    WHERE pi.PRODUCT_ID = oi.PRODUCT_ID
);

-- =============================================================================
-- TEST T06 : Validation des KPIs (cohérence interne)
-- =============================================================================
SELECT '--- T06 : VALIDATION DES KPIs ---' AS test FROM DUAL;

-- T06a : Le CA total des KPI régionaux = CA global
SELECT
    'T06a - CA KPI vs CA GLOBAL' AS test_id,
    ROUND(kpi.ca_kpi, 2)         AS ca_depuis_kpi,
    ROUND(src.ca_global, 2)      AS ca_global,
    ROUND(ABS(kpi.ca_kpi - src.ca_global), 2) AS ecart,
    CASE WHEN ABS(kpi.ca_kpi - src.ca_global) < 0.01
         THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT SUM(CHIFFRE_AFFAIRES) AS ca_kpi FROM DW_CENTRAL.V_KPI_CA_PAR_REGION) kpi,
    (SELECT SUM(ORDER_TOTAL) AS ca_global FROM DW_CENTRAL.GLOBAL_ORDERS) src;

-- T06b : Le top 10 produits contient bien exactement 10 lignes
SELECT
    'T06b - TOP 10 PRODUITS = 10 LIGNES' AS test_id,
    COUNT(*) AS nb_lignes,
    CASE WHEN COUNT(*) = 10 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM DW_CENTRAL.V_KPI_TOP10_PRODUITS;

-- T06c : Le top 10 clients contient bien exactement 10 lignes
SELECT
    'T06c - TOP 10 CLIENTS = 10 LIGNES' AS test_id,
    COUNT(*) AS nb_lignes,
    CASE WHEN COUNT(*) = 10 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM DW_CENTRAL.V_KPI_TOP10_CLIENTS;

-- =============================================================================
-- TEST T07 : Cohérence MV vs vues dynamiques
-- =============================================================================
SELECT '--- T07 : MV vs VUES DYNAMIQUES ---' AS test FROM DUAL;

-- T07a : MV_SALES_BY_REGION vs V_KPI_CA_PAR_REGION
-- La colonne de CA dans MV_SALES_BY_REGION s'appelle CHIFFRE_AFFAIRES
SELECT
    'T07a - MV REGION vs VUE DYNAMIQUE' AS test_id,
    ROUND(ABS(mv.ca_mv - vd.ca_vd), 2) AS ecart_ca,
    CASE WHEN ABS(mv.ca_mv - vd.ca_vd) < 0.01
         THEN 'PASS' ELSE 'FAIL (MV désynchronisée ?)' END AS resultat
FROM
    (SELECT SUM(CHIFFRE_AFFAIRES) AS ca_mv FROM DW_CENTRAL.MV_SALES_BY_REGION) mv,
    (SELECT SUM(CHIFFRE_AFFAIRES) AS ca_vd FROM DW_CENTRAL.V_KPI_CA_PAR_REGION) vd;

-- =============================================================================
-- TEST T08 : Test de connectivité des DB Links
-- =============================================================================
SELECT '--- T08 : CONNECTIVITÉ DB LINKS ---' AS test FROM DUAL;

-- T08a : DB Link vers PDB2
SELECT
    'T08a - LNK_PDB2 (PDB2 EU)' AS test_id,
    COUNT(*) AS nb_tables_accessibles,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM OE_EU.CUSTOMERS_EU@LNK_PDB2
WHERE ROWNUM <= 1;

-- T08b : DB Link vers PDB3
SELECT
    'T08b - LNK_PDB3 (PDB3 AS)' AS test_id,
    COUNT(*) AS nb_tables_accessibles,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM OE_AS.CUSTOMERS_AS@LNK_PDB3
WHERE ROWNUM <= 1;

-- =============================================================================
-- RÉCAPITULATIF FINAL
-- =============================================================================
SELECT '========================================' AS separateur FROM DUAL;
SELECT 'RÉSUMÉ DES TESTS' AS titre FROM DUAL;
SELECT '========================================' AS separateur FROM DUAL;

-- Affichage des volumes consolidés finaux
SELECT
    'VOLUMES CONSOLIDÉS' AS section,
    (SELECT COUNT(*) FROM DW_CENTRAL.GLOBAL_CUSTOMERS)   AS nb_clients,
    (SELECT COUNT(*) FROM DW_CENTRAL.GLOBAL_ORDERS)      AS nb_commandes,
    (SELECT COUNT(*) FROM DW_CENTRAL.GLOBAL_ORDER_ITEMS) AS nb_lignes_cmd,
    (SELECT ROUND(SUM(ORDER_TOTAL), 2) FROM DW_CENTRAL.GLOBAL_ORDERS) AS ca_total
FROM DUAL;

-- Distribution régionale
SELECT
    REGION_CODE,
    COUNT(*) AS nb_clients,
    TO_CHAR(MIN(COUNTRY_ID)) || '...' AS exemple_pays
FROM DW_CENTRAL.GLOBAL_CUSTOMERS
GROUP BY REGION_CODE
ORDER BY REGION_CODE;


COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 08
-- =============================================================================
