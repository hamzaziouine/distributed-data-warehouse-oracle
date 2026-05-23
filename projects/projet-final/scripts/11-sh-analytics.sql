-- =============================================================================
-- SCRIPT 11 : COUCHE ANALYTIQUE SH (SALES HISTORY)
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création de la couche analytique avancée basée sur le schéma
--                SH (Sales History) d'Oracle. Ce schéma est un entrepôt de
--                données fourni par Oracle, idéal pour les analyses multidimensionnelles.
--
--                Vues analytiques créées dans SH_CT :
--                  v_ventes_par_canal         — Ventes par canal de distribution
--                  v_ventes_par_periode       — Ventes par période temporelle
--                  v_tendance_trimestrielle   — Tendance et saisonnalité
--                  v_analyse_multidimensionnelle — Cube région x produit x temps
--                  v_top_produits_canal       — Meilleurs produits par canal
--                  v_performance_promotions   — Impact des promotions sur les ventes
--
--                MV créée :
--                  mv_sh_weekly_dashboard     — Tableau de bord hebdomadaire
--
-- Ordre        : Exécuter après 10-kpi-indicateurs.sql
-- =============================================================================

CONNECT sh_ct/Welcome1@pdb1

-- Nettoyage des objets SH_CT existants
BEGIN
    FOR v IN (SELECT view_name FROM user_views WHERE view_name != 'GLOBAL_SALES_ENRICHED') LOOP
        BEGIN EXECUTE IMMEDIATE 'DROP VIEW sh_ct.' || v.view_name;
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/
BEGIN
    FOR m IN (SELECT mview_name FROM user_mviews WHERE mview_name != 'MV_SALES_SUMMARY') LOOP
        EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW sh_ct.' || m.mview_name;
    END LOOP;
END;
/

-- =============================================================================
-- SECTION 1 : v_ventes_par_canal — Ventes par canal de distribution
-- =============================================================================

CREATE OR REPLACE VIEW sh_ct.v_ventes_par_canal AS
SELECT
    se.channel_id,
    se.channel_desc,
    se.channel_class,
    se.annee,
    se.trimestre,
    COUNT(*)                                AS nb_transactions,
    SUM(se.quantity_sold)                   AS qte_totale,
    ROUND(SUM(se.amount_sold), 2)           AS ca_total,
    ROUND(AVG(se.amount_sold), 2)           AS vente_moyenne,
    ROUND(SUM(se.amount_sold) /
          NULLIF(SUM(SUM(se.amount_sold)) OVER
                 (PARTITION BY se.annee, se.trimestre), 0) * 100, 2)
                                            AS pct_ca_trimestre,
    -- Part de marché cumulée sur toute la période
    ROUND(SUM(se.amount_sold) /
          NULLIF(SUM(SUM(se.amount_sold)) OVER (), 0) * 100, 2)
                                            AS part_marche_globale
FROM   sh_ct.global_sales_enriched se
GROUP  BY se.channel_id, se.channel_desc, se.channel_class,
          se.annee, se.trimestre
ORDER  BY se.annee, se.trimestre, ca_total DESC;

GRANT SELECT ON sh_ct.v_ventes_par_canal TO dw_admin;
-- =============================================================================
-- SECTION 2 : v_ventes_par_periode — Analyse temporelle complète
-- =============================================================================

CREATE OR REPLACE VIEW sh_ct.v_ventes_par_periode AS
SELECT
    se.annee,
    se.trimestre,
    se.mois_num,
    se.mois_desc,
    COUNT(*)                                AS nb_transactions,
    SUM(se.quantity_sold)                   AS qte_totale,
    ROUND(SUM(se.amount_sold), 2)           AS ca_total,
    ROUND(AVG(se.amount_sold), 2)           AS vente_moyenne,
    COUNT(DISTINCT se.cust_id)              AS nb_clients_uniques,
    COUNT(DISTINCT se.prod_id)              AS nb_produits_vendus,
    -- Cumul annuel
    SUM(SUM(se.amount_sold)) OVER (
        PARTITION BY se.annee
        ORDER BY se.mois_num
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                       AS ca_ytd,
    -- Variation vs mois précédent
    SUM(se.amount_sold) -
        LAG(SUM(se.amount_sold)) OVER (ORDER BY se.annee, se.mois_num)
                                            AS variation_ca,
    -- Variation vs même mois N-1
    SUM(se.amount_sold) -
        LAG(SUM(se.amount_sold), 12) OVER (ORDER BY se.annee, se.mois_num)
                                            AS variation_yoy
FROM   sh_ct.global_sales_enriched se
GROUP  BY se.annee, se.trimestre, se.mois_num, se.mois_desc
ORDER  BY se.annee, se.mois_num;

GRANT SELECT ON sh_ct.v_ventes_par_periode TO dw_admin;
-- =============================================================================
-- SECTION 3 : v_tendance_trimestrielle — Saisonnalité et tendances
-- =============================================================================

CREATE OR REPLACE VIEW sh_ct.v_tendance_trimestrielle AS
SELECT
    se.annee,
    se.trimestre,
    se.channel_desc,
    ROUND(SUM(se.amount_sold), 2)            AS ca_trimestre,
    SUM(se.quantity_sold)                    AS qte_trimestre,
    COUNT(DISTINCT se.cust_id)               AS clients_actifs,
    -- Indice de saisonnalité (ratio trimestre / moyenne annuelle * 100)
    ROUND(
        SUM(se.amount_sold) /
        NULLIF(AVG(SUM(se.amount_sold)) OVER
               (PARTITION BY se.annee, se.channel_desc), 0) * 100,
        1
    )                                        AS indice_saisonnalite,
    -- Croissance trimestrielle
    ROUND(
        (SUM(se.amount_sold) -
         LAG(SUM(se.amount_sold), 4) OVER
             (PARTITION BY se.trimestre, se.channel_desc ORDER BY se.annee)) /
        NULLIF(LAG(SUM(se.amount_sold), 4) OVER
               (PARTITION BY se.trimestre, se.channel_desc ORDER BY se.annee), 0) * 100,
        2
    )                                        AS croissance_yoy_pct
FROM   sh_ct.global_sales_enriched se
GROUP  BY se.annee, se.trimestre, se.channel_desc
ORDER  BY se.annee, se.trimestre, ca_trimestre DESC;

GRANT SELECT ON sh_ct.v_tendance_trimestrielle TO dw_admin;
-- =============================================================================
-- SECTION 4 : v_analyse_multidimensionnelle — Cube Région x Produit x Temps
-- Utilise CUBE pour générer toutes les combinaisons d'agrégation
-- =============================================================================

CREATE OR REPLACE VIEW sh_ct.v_analyse_multidimensionnelle AS
SELECT
    GROUPING_ID(
        se.cust_region_id,
        se.prod_category,
        se.annee
    )                                        AS grouping_id,
    CASE WHEN GROUPING(se.cust_region_id) = 1
         THEN 'TOUTES RÉGIONS'
         ELSE CASE se.cust_region_id
                  WHEN 10 THEN 'Europe'
                  WHEN 20 THEN 'Amérique'
                  WHEN 30 THEN 'Asie-Pacifique'
                  WHEN 40 THEN 'Océanie'
                  WHEN 50 THEN 'Moyen-Orient/Afrique'
                  ELSE         'Autre'
              END
    END                                      AS region_dim,
    CASE WHEN GROUPING(se.prod_category) = 1
         THEN 'TOUTES CATÉGORIES'
         ELSE se.prod_category
    END                                      AS categorie_dim,
    CASE WHEN GROUPING(se.annee) = 1
         THEN 'TOUTES ANNÉES'
         ELSE TO_CHAR(se.annee)
    END                                      AS annee_dim,
    COUNT(*)                                 AS nb_transactions,
    SUM(se.quantity_sold)                    AS qte_totale,
    ROUND(SUM(se.amount_sold), 2)            AS ca_total,
    ROUND(AVG(se.amount_sold), 2)            AS ca_moyen
FROM   sh_ct.global_sales_enriched se
GROUP  BY CUBE (se.cust_region_id, se.prod_category, se.annee)
ORDER  BY grouping_id, se.cust_region_id, se.prod_category, se.annee;

GRANT SELECT ON sh_ct.v_analyse_multidimensionnelle TO dw_admin;
-- =============================================================================
-- SECTION 5 : v_top_produits_canal — Meilleurs produits par canal
-- =============================================================================

CREATE OR REPLACE VIEW sh_ct.v_top_produits_canal AS
SELECT *
FROM (
    SELECT
        se.channel_id,
        se.channel_desc,
        se.prod_id,
        se.prod_name,
        se.prod_category,
        se.annee,
        SUM(se.quantity_sold)               AS qte_vendue,
        ROUND(SUM(se.amount_sold), 2)       AS ca_total,
        ROUND(AVG(se.amount_sold), 2)       AS vente_moy,
        RANK() OVER (
            PARTITION BY se.channel_id, se.annee
            ORDER BY SUM(se.amount_sold) DESC
        )                                   AS rang_dans_canal
    FROM   sh_ct.global_sales_enriched se
    GROUP  BY se.channel_id, se.channel_desc,
              se.prod_id, se.prod_name, se.prod_category, se.annee
)
WHERE rang_dans_canal <= 5
ORDER BY channel_id, annee, rang_dans_canal;

GRANT SELECT ON sh_ct.v_top_produits_canal TO dw_admin;
-- =============================================================================
-- SECTION 6 : v_performance_promotions — Impact des promotions sur les ventes
-- =============================================================================

CREATE OR REPLACE VIEW sh_ct.v_performance_promotions AS
SELECT
    se.promo_id,
    se.promo_name,
    se.promo_category,
    se.annee,
    se.trimestre,
    COUNT(*)                                AS nb_transactions_promo,
    SUM(se.quantity_sold)                   AS qte_sous_promo,
    ROUND(SUM(se.amount_sold), 2)           AS ca_sous_promo,
    ROUND(AVG(se.amount_sold), 2)           AS vente_moy_promo,
    COUNT(DISTINCT se.cust_id)              AS nb_clients_touches,
    COUNT(DISTINCT se.prod_id)              AS nb_produits_promus,
    -- Comparer avec ventes sans promotion (promo_id = 999 = pas de promo dans SH)
    ROUND(
        SUM(se.amount_sold) /
        NULLIF(SUM(SUM(se.amount_sold)) OVER
               (PARTITION BY se.annee, se.trimestre), 0) * 100, 2
    )                                       AS pct_ca_avec_promo
FROM   sh_ct.global_sales_enriched se
GROUP  BY se.promo_id, se.promo_name, se.promo_category,
          se.annee, se.trimestre
ORDER  BY se.annee, se.trimestre, ca_sous_promo DESC;

GRANT SELECT ON sh_ct.v_performance_promotions TO dw_admin;
-- =============================================================================
-- SECTION 7 : MV_SH_WEEKLY_DASHBOARD — Tableau de bord hebdomadaire
-- Rafraîchi une fois par semaine (données historiques stables)
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW sh_ct.mv_sh_weekly_dashboard';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE MATERIALIZED VIEW sh_ct.mv_sh_weekly_dashboard
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    se.annee,
    se.trimestre,
    se.mois_num,
    se.mois_desc,
    se.channel_id,
    se.channel_desc,
    se.channel_class,
    se.prod_category,
    se.cust_region_id,
    COUNT(*)                                  AS nb_transactions,
    SUM(se.quantity_sold)                     AS qte_totale,
    ROUND(SUM(se.amount_sold), 2)             AS ca_total,
    ROUND(AVG(se.amount_sold), 2)             AS ca_moyen,
    COUNT(DISTINCT se.cust_id)                AS nb_clients_uniques,
    COUNT(DISTINCT se.prod_id)                AS nb_produits_distincts
FROM   sh_ct.global_sales_enriched se
GROUP  BY
    se.annee, se.trimestre, se.mois_num, se.mois_desc,
    se.channel_id, se.channel_desc, se.channel_class,
    se.prod_category, se.cust_region_id;

CREATE INDEX sh_ct.idx_mv_wd_annee   ON sh_ct.mv_sh_weekly_dashboard (annee);
CREATE INDEX sh_ct.idx_mv_wd_channel ON sh_ct.mv_sh_weekly_dashboard (channel_id);
CREATE INDEX sh_ct.idx_mv_wd_region  ON sh_ct.mv_sh_weekly_dashboard (cust_region_id);

GRANT SELECT ON sh_ct.mv_sh_weekly_dashboard TO dw_admin;
-- Job de rafraîchissement hebdomadaire (lundi à 02h00)
CONNECT sh_ct/Welcome1@pdb1
BEGIN
    BEGIN
        DBMS_SCHEDULER.DROP_JOB('JOB_REFRESH_SH_WEEKLY', force => TRUE);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_SH_WEEKLY',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN
                               DBMS_MVIEW.REFRESH(
                                   ''SH_CT.MV_SH_WEEKLY_DASHBOARD'',
                                   method => ''C'',
                                   atomic_refresh => TRUE
                               );
                           END;',
        start_date      => NEXT_DAY(TRUNC(SYSDATE), 'MONDAY') + INTERVAL '2' HOUR,
        repeat_interval => 'FREQ=WEEKLY;BYDAY=MON;BYHOUR=2;BYMINUTE=0;BYSECOND=0',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Rafraîchissement tableau de bord SH hebdomadaire (lundi 02h00)'
    );
END;
/

-- =============================================================================
-- SECTION 8 : VERIFICATION
-- =============================================================================

SELECT 'v_ventes_par_canal'            AS vue, COUNT(*) AS nb FROM sh_ct.v_ventes_par_canal           UNION ALL
SELECT 'v_ventes_par_periode',          COUNT(*) FROM sh_ct.v_ventes_par_periode          UNION ALL
SELECT 'v_tendance_trimestrielle',      COUNT(*) FROM sh_ct.v_tendance_trimestrielle      UNION ALL
SELECT 'v_top_produits_canal',          COUNT(*) FROM sh_ct.v_top_produits_canal          UNION ALL
SELECT 'v_performance_promotions',      COUNT(*) FROM sh_ct.v_performance_promotions      UNION ALL
SELECT 'mv_sh_weekly_dashboard',        COUNT(*) FROM sh_ct.mv_sh_weekly_dashboard;
-- Aperçu du cube multidimensionnel (totaux uniquement)
SELECT region_dim, categorie_dim, annee_dim, ca_total
FROM   sh_ct.v_analyse_multidimensionnelle
WHERE  grouping_id = 7  -- Total général toutes dimensions
ORDER  BY ca_total DESC
FETCH  FIRST 5 ROWS ONLY;

SELECT 'COUCHE ANALYTIQUE SH CREEE AVEC SUCCES' AS statut FROM dual;
