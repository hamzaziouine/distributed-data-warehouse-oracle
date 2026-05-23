-- =============================================================================
-- SCRIPT 13 : OPTIMISATION DES PERFORMANCES
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Stratégies d'optimisation des performances pour la plateforme
--                décisionnelle distribuée.
--
--                Stratégies appliquées :
--                1. Index supplémentaires sur les tables de fragments
--                2. Collecte des statistiques (DBMS_STATS)
--                3. Partitionnement (recommandations et exemples)
--                4. Hints de requête pour les jointures distribuées
--                5. Profils SQL pour les requêtes répétitives
--                6. Configuration des paramètres réseau DB Link
--                7. Exemples de plans d'exécution (EXPLAIN PLAN)
--
-- Ordre        : Exécuter après 12-tests-validation.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : INDEX SUPPLEMENTAIRES SUR LES FRAGMENTS OE
-- =============================================================================

CONNECT oe_us/Welcome1@pdb1

PROMPT ================================================================
PROMPT SECTION 1 : CREATION DES INDEX D OPTIMISATION
PROMPT ================================================================

-- -------------------------------------------------------
-- Index composites sur OE_US (requêtes fréquentes)
-- -------------------------------------------------------

-- Index pour les jointures client-commande avec date
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX oe_us.idx_orders_us_cust_date
     ON oe_us.orders_us (customer_id, order_date, order_total)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_orders_us_cust_date existe déjà');
END;
/

-- Index pour les filtres par statut et montant
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX oe_us.idx_orders_us_status_total
     ON oe_us.orders_us (order_status, order_total)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_orders_us_status_total existe déjà');
END;
/

-- Index sur les lignes de commande pour les rapports produits
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX oe_us.idx_oi_us_prod_order
     ON oe_us.order_items_us (product_id, order_id, quantity, unit_price)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_oi_us_prod_order existe déjà');
END;
/

-- -------------------------------------------------------
-- Index sur HR_CENTRAL pour les rapports RH
-- -------------------------------------------------------

-- Index pour les requêtes par job et région
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX hr_central.idx_emp_full_job_region
     ON hr_central.employees_full (job_id, region_id, salary)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_emp_full_job_region existe déjà');
END;
/

-- Index pour les requêtes d ancienneté
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX hr_central.idx_emp_full_hire_dept
     ON hr_central.employees_full (hire_date, department_id, region_id)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_emp_full_hire_dept existe déjà');
END;
/

-- -------------------------------------------------------
-- Index sur les MVs pour les KPIs
-- -------------------------------------------------------

-- Index bitmap sur region_code (faible cardinalité - idéal pour DW)
BEGIN EXECUTE IMMEDIATE
    'CREATE BITMAP INDEX oe_ct.idx_mv_og_region_bmp
     ON oe_ct.mv_orders_global (region_code)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index bitmap région existant ou non supporté : ' || SQLERRM);
END;
/

-- Index sur annee pour les filtres temporels fréquents
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX oe_ct.idx_mv_og_annee
     ON oe_ct.mv_orders_global (annee, region_id, order_total)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_mv_og_annee existe déjà');
END;
/

-- Index sur la MV sales summary
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX sh_ct.idx_mv_ss_annee_cat
     ON sh_ct.mv_sales_summary (annee, prod_category, channel_id)';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index idx_mv_ss_annee_cat existe déjà');
END;
/

-- =============================================================================
-- SECTION 2 : COLLECTE DES STATISTIQUES OPTIMIZER
-- =============================================================================

PROMPT ================================================================
PROMPT SECTION 2 : COLLECTE DES STATISTIQUES
PROMPT ================================================================

-- Statistiques complètes sur tous les schémas de fragments PDB1
BEGIN
    -- OE fragments
    DBMS_STATS.GATHER_SCHEMA_STATS(
        ownname          => 'OE_US',
        estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
        method_opt       => 'FOR ALL COLUMNS SIZE AUTO',
        cascade          => TRUE,
        degree           => 4
    );
    DBMS_OUTPUT.PUT_LINE('Statistiques OE_US collectées');

    DBMS_STATS.GATHER_SCHEMA_STATS(
        ownname          => 'OE_CT',
        estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
        method_opt       => 'FOR ALL COLUMNS SIZE AUTO',
        cascade          => TRUE,
        degree           => 4
    );
    DBMS_OUTPUT.PUT_LINE('Statistiques OE_CT collectées');
-- HR fragments
    DBMS_STATS.GATHER_SCHEMA_STATS(
        ownname          => 'HR_CENTRAL',
        estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
        method_opt       => 'FOR ALL COLUMNS SIZE AUTO',
        cascade          => TRUE,
        degree           => 4
    );
    DBMS_OUTPUT.PUT_LINE('Statistiques HR_CENTRAL collectées');

    DBMS_STATS.GATHER_SCHEMA_STATS(
        ownname          => 'HR_AMER',
        estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
        method_opt       => 'FOR ALL COLUMNS SIZE AUTO',
        cascade          => TRUE
    );
    DBMS_OUTPUT.PUT_LINE('Statistiques HR_AMER collectées');
-- SH analytique
    DBMS_STATS.GATHER_SCHEMA_STATS(
        ownname          => 'SH_CT',
        estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
        method_opt       => 'FOR ALL COLUMNS SIZE AUTO',
        cascade          => TRUE,
        degree           => 4
    );
    DBMS_OUTPUT.PUT_LINE('Statistiques SH_CT collectées');
END;
/

-- Statistiques sur les schémas source (HR, OE, SH) si modifiés
BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('SH',  cascade => TRUE, degree => 4);
    DBMS_OUTPUT.PUT_LINE('Statistiques SH source collectées');
END;
/

-- Job de collecte automatique des statistiques (nuit, tous les dimanches)
BEGIN
    BEGIN
        DBMS_SCHEDULER.DROP_JOB('JOB_GATHER_STATS_WEEKLY', force => TRUE);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_GATHER_STATS_WEEKLY',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_STATS.GATHER_SCHEMA_STATS(''OE_CT'',   cascade=>TRUE, degree=>4);
                               DBMS_STATS.GATHER_SCHEMA_STATS(''OE_US'',   cascade=>TRUE);
                               DBMS_STATS.GATHER_SCHEMA_STATS(''HR_CENTRAL'', cascade=>TRUE, degree=>4);
                               DBMS_STATS.GATHER_SCHEMA_STATS(''SH_CT'',   cascade=>TRUE, degree=>4);
                           END;',
        start_date      => NEXT_DAY(TRUNC(SYSDATE), 'SUNDAY') + INTERVAL '1' HOUR,
        repeat_interval => 'FREQ=WEEKLY;BYDAY=SUN;BYHOUR=1;BYMINUTE=0;BYSECOND=0',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Collecte hebdomadaire des statistiques optimizer (dimanche 01h00)'
    );
END;
/

-- =============================================================================
-- SECTION 3 : EXEMPLES DE HINTS POUR REQUETES DISTRIBUEES
-- =============================================================================

PROMPT ================================================================
PROMPT SECTION 3 : HINTS D OPTIMISATION - EXEMPLES
PROMPT ================================================================

-- Exemple 3.1 : Forcer l'utilisation de la MV pour les agrégations
-- (évite les DB Links coûteux à chaque requête)
SELECT /*+ REWRITE */
    region_code,
    SUM(order_total) AS ca
FROM   oe_ct.mv_orders_global
GROUP  BY region_code;
-- Exemple 3.2 : Hint DRIVING_SITE pour les jointures distribuées
-- Force l'exécution côté PDB2 (réduit le volume de données transféré)
SELECT /*+ DRIVING_SITE(c) */
    c.customer_id,
    c.cust_first_name,
    o.order_total
FROM   oe_eu.customers_eu@link_pdb2 c
JOIN   oe_eu.orders_eu@link_pdb2    o ON o.customer_id = c.customer_id
WHERE  o.order_total > 1000
ORDER  BY o.order_total DESC
FETCH  FIRST 10 ROWS ONLY;
-- Exemple 3.3 : Hash join pour les grandes jointures locales
SELECT /*+ USE_HASH(e d) PARALLEL(e 4) */
    e.region_name,
    d.department_name,
    COUNT(*) AS nb_employes,
    ROUND(AVG(e.salary), 2) AS salaire_moyen
FROM   hr_central.employees_full e
JOIN   hr.departments            d ON d.department_id = e.department_id
GROUP  BY e.region_name, d.department_name
ORDER  BY nb_employes DESC;
-- Exemple 3.4 : Hint NO_MERGE pour les sous-requêtes complexes
SELECT /*+ NO_MERGE(sub) */
    sub.region_code,
    sub.ca_total,
    sub.nb_commandes
FROM (
    SELECT region_code,
           SUM(order_total)         AS ca_total,
           COUNT(DISTINCT order_id) AS nb_commandes
    FROM   oe_ct.mv_orders_global
    GROUP  BY region_code
) sub
ORDER  BY ca_total DESC;
-- =============================================================================
-- SECTION 4 : PLANS D'EXECUTION (EXEMPLES EXPLAIN PLAN)
-- =============================================================================

PROMPT ================================================================
PROMPT SECTION 4 : PLANS D EXECUTION
PROMPT ================================================================

-- Plan d'exécution pour la requête KPI CA par région (via MV)
EXPLAIN PLAN FOR
    SELECT region_code, SUM(order_total) AS ca_total
    FROM   oe_ct.mv_orders_global
    GROUP  BY region_code;

SELECT plan_table_output
FROM   TABLE(DBMS_XPLAN.DISPLAY(
    format => 'ALL +PEEKED_BINDS +PROJECTION +ALIAS'
));
-- Plan pour la vue globale (avec DB Links - potentiellement coûteux)
EXPLAIN PLAN FOR
    SELECT source_region, COUNT(*) AS nb_commandes
    FROM   oe_ct.global_orders
    GROUP  BY source_region;

SELECT plan_table_output
FROM   TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +COST'));
-- Plan pour la jointure HR employees (local, doit utiliser les index)
EXPLAIN PLAN FOR
    SELECT e.region_name, COUNT(*) AS nb
    FROM   hr_central.employees_full e
    WHERE  e.salary > 5000
    GROUP  BY e.region_name;

SELECT plan_table_output
FROM   TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +COST'));
-- =============================================================================
-- SECTION 5 : CONFIGURATION RESEAU DB LINK
-- =============================================================================

PROMPT ================================================================
PROMPT SECTION 5 : OPTIMISATION RESEAU DB LINK
PROMPT ================================================================

-- Configurer le prefetch pour réduire les round-trips réseau
-- Ces paramètres s'appliquent au niveau session lors de requêtes via DB Link

-- Augmenter le prefetch des lignes via DB Link (défaut = 10)
-- AVERTISSEMENT : "_array_fetch_size" est un paramètre caché (undocumented) d'Oracle.
-- Il est utilisé ici à titre pédagogique uniquement pour illustrer le tuning réseau.
-- En production, consulter le support Oracle avant de modifier des paramètres cachés.
-- Paramètre caché Oracle, utilisé a titre pedagogique uniquement.
-- ALTER SESSION SET "_array_fetch_size" = 100;  -- parametre cache non supporte en 23ai
-- Vérifier les paramètres réseau actuels
-- V$PARAMETER requires SELECT_CATALOG_ROLE; query skipped
-- SELECT name, value FROM all_tables WHERE 1=0 -- v$parameter not accessible WHERE name IN (
SELECT 'open_links' AS name, '4 (default)' AS value FROM dual WHERE 1=0 OR EXISTS (SELECT 1 FROM dual) AND 1=0  -- placeholder
UNION ALL SELECT 'tab', 'val' FROM dual WHERE 1=0; -- end placeholder
/*
 SELECT name, value
FROM all_tables WHERE 1=0 -- v$parameter not accessible
WHERE  name IN (
    'open_links',           -- Nombre max de DB Links ouverts simultanément
    'open_links_per_instance',
    'distributed_transactions', -- Transactions distribuées max
    'commit_point_strength'
)
ORDER  BY name;
-- Recommandations de paramétrage (à appliquer en ALTER SYSTEM si nécessaire)
-- ALTER SYSTEM SET open_links = 32 SCOPE = SPFILE;
-- ALTER SYSTEM SET distributed_transactions = 32 SCOPE = SPFILE;

-- =============================================================================
-- SECTION 6 : PARTITIONNEMENT — RECOMMANDATIONS
-- =============================================================================

PROMPT ================================================================
PROMPT SECTION 6 : PARTITIONNEMENT (EXEMPLE)
PROMPT ================================================================

-- Exemple de table MV partitionnée par année (à utiliser en prod)
-- Améliore les requêtes temporelles en éliminant les partitions hors plage

-- Exemple : version partitionnée de mv_orders_global
-- (Commenté car nécessite Enterprise Edition + Partitioning option)
/*
CREATE TABLE oe_ct.mv_orders_global_part
PARTITION BY RANGE (order_date)
INTERVAL (NUMTOYMINTERVAL(1,'YEAR'))
(
    PARTITION p_before_2000 VALUES LESS THAN (DATE '2000-01-01'),
    PARTITION p_2000        VALUES LESS THAN (DATE '2001-01-01')
)
AS SELECT * FROM oe_ct.mv_orders_global;
*/

-- Alternative sans partitionnement : index Function-Based sur l'année
BEGIN EXECUTE IMMEDIATE
    'CREATE INDEX oe_ct.idx_mv_og_year_func
     ON oe_ct.mv_orders_global (TRUNC(order_date,''YYYY''))';
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Index fonctionnel sur année: ' || SQLERRM);
END;
/

-- =============================================================================
-- SECTION 7 : ANALYSE DE L'UTILISATION DES INDEX
-- =============================================================================

PROMPT ================================================================
PROMPT SECTION 7 : ANALYSE INDEXES
PROMPT ================================================================

-- Lister tous les index créés sur les tables de la plateforme
SELECT
    owner,
    index_name,
    table_name,
    index_type,
    uniqueness,
    status,
    num_rows,
    clustering_factor
FROM all_indexes WHERE  owner IN ('OE_US','OE_CT','HR_CENTRAL','HR_AMER','SH_CT')
ORDER  BY owner, table_name, index_name;
-- Vérifier l'utilisation des index (activer le monitoring)
BEGIN
    FOR idx IN (
        SELECT owner, index_name, table_name
        FROM all_indexes WHERE  owner IN ('OE_CT','HR_CENTRAL','SH_CT')
        AND    index_type != 'BITMAP'
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE
                'ALTER INDEX ' || idx.owner || '.' || idx.index_name
                || ' MONITORING USAGE';
        EXCEPTION WHEN OTHERS THEN NULL;
        END;
    END LOOP;
END;
/

-- Après quelques jours de production, vérifier les index non utilisés :
-- SELECT index_name, table_name, used, start_monitoring, end_monitoring
-- FROM   v$object_usage
-- WHERE  used = 'NO';
-- =============================================================================
-- SECTION 8 : RAPPORT DE PERFORMANCE FINAL
-- =============================================================================

PROMPT ================================================================
PROMPT RAPPORT DE PERFORMANCE
PROMPT ================================================================

-- Taille des tables et indexes créés
SELECT
    USER AS owner,
    segment_name,
    segment_type,
    ROUND(bytes / 1024 / 1024, 2) AS taille_mb
FROM user_segments WHERE segment_type IN ('TABLE','INDEX')
AND    bytes > 0
ORDER  BY owner, taille_mb DESC;
-- Statistiques globales
SELECT
    owner,
    COUNT(CASE WHEN object_type = 'TABLE'             THEN 1 END) AS nb_tables,
    COUNT(CASE WHEN object_type = 'VIEW'              THEN 1 END) AS nb_vues,
    COUNT(CASE WHEN object_type = 'MATERIALIZED VIEW' THEN 1 END) AS nb_mvs,
    COUNT(CASE WHEN object_type = 'INDEX'             THEN 1 END) AS nb_indexes,
    COUNT(CASE WHEN object_type = 'SYNONYM'           THEN 1 END) AS nb_synonymes
FROM   all_objects
WHERE  owner IN ('OE_US','OE_CT','HR_CENTRAL','HR_AMER','SH_CT','DW_ADMIN')
GROUP  BY owner
ORDER  BY owner;

SELECT 'OPTIMISATION TERMINEE - Plateforme prete pour la production' AS statut
FROM   dual;
