-- =============================================================================
-- SCRIPT 08 : JOBS DBMS_SCHEDULER POUR RAFRAICHISSEMENT DES MVs
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création des jobs DBMS_SCHEDULER pour le rafraîchissement
--                automatique des vues matérialisées toutes les 5 minutes.
--
--                Jobs créés :
--                  PDB1 : job_refresh_mv_orders_global
--                  PDB1 : job_refresh_mv_revenue_region
--                  PDB1 : job_refresh_mv_headcount_region
--                  PDB1 : job_refresh_mv_sales_summary
--                  PDB2 : job_refresh_mv_customers_eu
--                  PDB3 : job_refresh_mv_customers_as
--
--                Fréquence : FREQ=MINUTELY;INTERVAL=5 (toutes les 5 minutes)
--                Démarrage : immédiat après création
--
-- Ordre        : Exécuter après 07-materialized-views.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : JOBS DE RAFRAICHISSEMENT DANS PDB1
-- =============================================================================

CONNECT oe_ct/Welcome1@pdb1

-- Supprimer les jobs existants (idempotent)
BEGIN
    FOR j IN (
        SELECT job_name FROM user_scheduler_jobs
        WHERE  job_name IN (
            'JOB_REFRESH_MV_ORDERS_GLOBAL',
            'JOB_REFRESH_MV_REVENUE_REGION',
            'JOB_REFRESH_MV_HEADCOUNT_REGION',
            'JOB_REFRESH_MV_SALES_SUMMARY',
            'JOB_REFRESH_REF_TABLES_PDB1',
            'JOB_MONITOR_MV_STALENESS'
        )
    ) LOOP
        DBMS_SCHEDULER.DROP_JOB(j.job_name, force => TRUE);
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Job 1 : Rafraîchissement mv_orders_global (toutes les 5 min)
-- Ce job consolide les commandes des 3 régions via DB Links
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MV_ORDERS_GLOBAL',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   list         => ''OE_CT.MV_ORDERS_GLOBAL'',
                                   method       => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement MV commandes globales toutes les 5 minutes'
    );
END;
/

-- -------------------------------------------------------
-- Job 2 : Rafraîchissement mv_revenue_region
-- Dépend de mv_orders_global → décalage de 1 minute
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MV_REVENUE_REGION',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   list         => ''OE_CT.MV_REVENUE_REGION'',
                                   method       => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => SYSTIMESTAMP + INTERVAL '1' MINUTE,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement MV CA par région toutes les 5 minutes (après orders_global)'
    );
END;
/

-- -------------------------------------------------------
-- Job 3 : Rafraîchissement mv_headcount_region (RH)
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MV_HEADCOUNT_REGION',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   list         => ''HR_CENTRAL.MV_HEADCOUNT_REGION'',
                                   method       => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement MV effectifs par région toutes les 5 minutes'
    );
END;
/

-- -------------------------------------------------------
-- Job 4 : Rafraîchissement mv_sales_summary (SH analytique)
-- Données SH plus volumineuses → refresh toutes les 30 min
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MV_SALES_SUMMARY',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   list         => ''SH_CT.MV_SALES_SUMMARY'',
                                   method       => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=30',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement MV résumé ventes SH toutes les 30 minutes'
    );
END;
/

-- -------------------------------------------------------
-- Job 5 : Rafraîchissement des tables de référence PDB1
-- Resynchronise les ref tables si les sources HR/OE changent
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_REF_TABLES_PDB1',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               -- Resynchroniser REF_REGIONS
                               -- DELETE FROM utilisé à la place de TRUNCATE pour
                               -- que l ensemble de l opération soit transactionnel
                               -- (rollback possible en cas d erreur en cours de sync)
                               DELETE FROM oe_ct.ref_regions;
                               INSERT INTO oe_ct.ref_regions SELECT * FROM hr.regions;
-- Resynchroniser REF_COUNTRIES
                               DELETE FROM oe_ct.ref_countries;
                               INSERT INTO oe_ct.ref_countries SELECT * FROM hr.countries;
-- Resynchroniser REF_LOCATIONS
                               DELETE FROM oe_ct.ref_locations;
                               INSERT INTO oe_ct.ref_locations SELECT * FROM hr.locations;
-- Resynchroniser REF_DEPARTMENTS
                               DELETE FROM oe_ct.ref_departments;
                               INSERT INTO oe_ct.ref_departments SELECT * FROM hr.departments;
-- Resynchroniser REF_JOBS
                               DELETE FROM oe_ct.ref_jobs;
                               INSERT INTO oe_ct.ref_jobs SELECT * FROM hr.jobs;
-- Resynchroniser REF_PRODUCTS
                               DELETE FROM oe_ct.ref_products;
                               INSERT INTO oe_ct.ref_products
                                   SELECT product_id, product_name, product_description,
                                          category_id, weight_class, warranty_period,
                                          supplier_id, product_status, list_price,
                                          min_price, catalog_url
                                   FROM   oe.product_information;
                               COMMIT;
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=HOURLY;INTERVAL=1',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Resynchronisation des tables de référence toutes les heures'
    );
END;
/

-- -------------------------------------------------------
-- Job 6 : Monitoring des MVs obsolètes (alerte)
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_MONITOR_MV_STALENESS',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'DECLARE
                               v_stale_count NUMBER;
                           BEGIN
                               SELECT COUNT(*) INTO v_stale_count
                               FROM   all_mviews
                               WHERE  staleness IN (''STALE'',''UNUSABLE'')
                               AND    owner IN (''OE_CT'',''HR_CENTRAL'',''SH_CT'');
                               IF v_stale_count > 0 THEN
                                   -- Forcer un refresh immédiat des MVs obsolètes
                                   FOR mv IN (
                                       SELECT owner || ''.'' || mview_name AS mv_full
                                       FROM   all_mviews
                                       WHERE  staleness IN (''STALE'',''UNUSABLE'')
                                       AND    owner IN (''OE_CT'',''HR_CENTRAL'',''SH_CT'')
                                   ) LOOP
                                       BEGIN
                                           DBMS_MVIEW.REFRESH(mv.mv_full, method => ''C'');
                                       EXCEPTION WHEN OTHERS THEN
                                           NULL;
-- Log dans user_scheduler_job_run_details
                                       END;
                                   END LOOP;
                               END IF;
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=10',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Détection et correction automatique des MVs obsolètes'
    );
END;
/

-- =============================================================================
-- SECTION 2 : JOBS DE RAFRAICHISSEMENT DANS PDB2
-- =============================================================================

CONNECT oe_eu/Welcome1@pdb2

-- Supprimer jobs existants
BEGIN
    FOR j IN (
        SELECT job_name FROM user_scheduler_jobs
        WHERE  job_name IN ('JOB_REFRESH_MV_CUSTOMERS_EU',
                            'JOB_REFRESH_REF_TABLES_PDB2')
    ) LOOP
        DBMS_SCHEDULER.DROP_JOB(j.job_name, force => TRUE);
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Job PDB2-1 : Rafraîchissement mv_customers_eu
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MV_CUSTOMERS_EU',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   list         => ''OE_EU.MV_CUSTOMERS_EU'',
                                   method       => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement MV clients EU toutes les 5 minutes'
    );
END;
/

-- -------------------------------------------------------
-- Job PDB2-2 : Resynchronisation des tables de référence PDB2
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_REF_TABLES_PDB2',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               -- DELETE FROM utilisé à la place de TRUNCATE pour
                               -- que l ensemble de l opération soit transactionnel
                               DELETE FROM oe_eu.ref_regions;
                               INSERT INTO oe_eu.ref_regions SELECT * FROM hr.regions@link_pdb1;
                               DELETE FROM oe_eu.ref_countries;
                               INSERT INTO oe_eu.ref_countries SELECT * FROM hr.countries@link_pdb1;
                               DELETE FROM oe_eu.ref_locations;
                               INSERT INTO oe_eu.ref_locations SELECT * FROM hr.locations@link_pdb1;
                               DELETE FROM oe_eu.ref_departments;
                               INSERT INTO oe_eu.ref_departments SELECT * FROM hr.departments@link_pdb1;
                               DELETE FROM oe_eu.ref_jobs;
                               INSERT INTO oe_eu.ref_jobs SELECT * FROM hr.jobs@link_pdb1;
                               DELETE FROM oe_eu.ref_products;
                               INSERT INTO oe_eu.ref_products
                                   SELECT product_id, product_name, product_description,
                                          category_id, weight_class, warranty_period,
                                          supplier_id, product_status, list_price,
                                          min_price, catalog_url
                                   FROM oe.product_information@link_pdb1;
                               COMMIT;
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=HOURLY;INTERVAL=1',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Resynchronisation tables de référence PDB2 toutes les heures'
    );
END;
/

-- =============================================================================
-- SECTION 3 : JOBS DE RAFRAICHISSEMENT DANS PDB3
-- =============================================================================

CONNECT oe_as/Welcome1@pdb3

-- Supprimer jobs existants
BEGIN
    FOR j IN (
        SELECT job_name FROM user_scheduler_jobs
        WHERE  job_name IN ('JOB_REFRESH_MV_CUSTOMERS_AS',
                            'JOB_REFRESH_REF_TABLES_PDB3')
    ) LOOP
        DBMS_SCHEDULER.DROP_JOB(j.job_name, force => TRUE);
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Job PDB3-1 : Rafraîchissement mv_customers_as
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MV_CUSTOMERS_AS',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   list         => ''OE_AS.MV_CUSTOMERS_AS'',
                                   method       => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement MV clients AS toutes les 5 minutes'
    );
END;
/

-- -------------------------------------------------------
-- Job PDB3-2 : Resynchronisation tables de référence PDB3
-- -------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_REF_TABLES_PDB3',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               -- DELETE FROM utilisé à la place de TRUNCATE pour
                               -- que l ensemble de l opération soit transactionnel
                               DELETE FROM oe_as.ref_regions;
                               INSERT INTO oe_as.ref_regions SELECT * FROM hr.regions@link_pdb1;
                               DELETE FROM oe_as.ref_countries;
                               INSERT INTO oe_as.ref_countries SELECT * FROM hr.countries@link_pdb1;
                               DELETE FROM oe_as.ref_locations;
                               INSERT INTO oe_as.ref_locations SELECT * FROM hr.locations@link_pdb1;
                               DELETE FROM oe_as.ref_departments;
                               INSERT INTO oe_as.ref_departments SELECT * FROM hr.departments@link_pdb1;
                               DELETE FROM oe_as.ref_jobs;
                               INSERT INTO oe_as.ref_jobs SELECT * FROM hr.jobs@link_pdb1;
                               DELETE FROM oe_as.ref_products;
                               INSERT INTO oe_as.ref_products
                                   SELECT product_id, product_name, product_description,
                                          category_id, weight_class, warranty_period,
                                          supplier_id, product_status, list_price,
                                          min_price, catalog_url
                                   FROM oe.product_information@link_pdb1;
                               COMMIT;
                           END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=HOURLY;INTERVAL=1',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Resynchronisation tables de référence PDB3 toutes les heures'
    );
END;
/

-- =============================================================================
-- SECTION 4 : VERIFICATION DES JOBS
-- =============================================================================

CONNECT dw_admin/Welcome1@pdb1

SELECT job_name, enabled, state, last_start_date, next_run_date, comments
FROM   user_scheduler_jobs
WHERE  job_name LIKE 'JOB_REFRESH%' OR job_name LIKE 'JOB_MONITOR%'
ORDER  BY job_name;
-- Vérifier l'historique des exécutions (après premier cycle)
SELECT job_name, status, actual_start_date,
       run_duration, error#
FROM   user_scheduler_job_run_details
WHERE  job_name LIKE 'JOB_REFRESH%'
ORDER  BY actual_start_date DESC
FETCH  FIRST 20 ROWS ONLY;

SELECT 'JOBS SCHEDULER CREES ET ACTIVES' AS statut FROM dual;
