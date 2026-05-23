-- =============================================================================
-- SCRIPT 10 : VUES KPI ET INDICATEURS COMMERCIAUX / RH
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création de toutes les vues KPI pour les tableaux de bord
--                décisionnels. Deux familles d'indicateurs :
--
--                INDICATEURS COMMERCIAUX (OE) :
--                  v_ca_par_region       — Chiffre d'affaires par région
--                  v_ca_par_produit      — CA par produit
--                  v_ca_par_mois         — CA mensuel (tendance)
--                  v_nb_commandes_region — Nombre de commandes par région
--                  v_top10_produits      — Top 10 produits par CA
--                  v_top10_clients       — Top 10 clients par CA
--                  v_evolution_mensuelle — Évolution mensuelle avec variation %
--
--                INDICATEURS RH (HR) :
--                  v_effectif_region         — Effectifs par région
--                  v_effectif_departement    — Effectifs par département
--                  v_repartition_geographique — Répartition par pays
--                  v_anciennete_moyenne      — Ancienneté moyenne par région
--
-- Ordre        : Exécuter après 09-vues-globales.sql
-- Schémas cibles : OE_CT, HR_CENTRAL (dans PDB1)
-- =============================================================================

CONNECT oe_ct/Welcome1@pdb1

-- =============================================================================
-- SECTION 1 : INDICATEURS COMMERCIAUX — CHIFFRE D'AFFAIRES
-- =============================================================================

-- -------------------------------------------------------
-- v_ca_par_region : CA total, moyen, min/max par région
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_ca_par_region'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- NOTE : ORDER BY est interdit dans les définitions de vues Oracle.
--        Trier dans la requête appelante (SELECT ... FROM v_ca_par_region ORDER BY ca_total DESC).
CREATE OR REPLACE VIEW oe_ct.v_ca_par_region AS
SELECT
    og.region_id,
    og.region_code,
    CASE og.region_id
        WHEN 10 THEN 'Europe'
        WHEN 20 THEN 'Amérique'
        WHEN 30 THEN 'Asie-Pacifique'
        WHEN 40 THEN 'Océanie'
        WHEN 50 THEN 'Moyen-Orient / Afrique'
        ELSE         'Autre'
    END                                    AS region_libelle,
    COUNT(DISTINCT og.order_id)            AS nb_commandes,
    COUNT(DISTINCT og.customer_id)         AS nb_clients_actifs,
    SUM(og.order_total)                    AS ca_total,
    ROUND(AVG(og.order_total), 2)          AS panier_moyen,
    MIN(og.order_total)                    AS commande_min,
    MAX(og.order_total)                    AS commande_max,
    ROUND(SUM(og.order_total) /
          NULLIF(SUM(SUM(og.order_total)) OVER (), 0) * 100, 2)
                                           AS pct_ca_total
FROM   oe_ct.mv_orders_global og
GROUP  BY og.region_id, og.region_code;

GRANT SELECT ON oe_ct.v_ca_par_region TO dw_admin, oe_ro;
-- -------------------------------------------------------
-- v_ca_par_produit : CA par produit avec classement
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_ca_par_produit'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW oe_ct.v_ca_par_produit AS
SELECT
    oi.product_id,
    oi.product_name,
    oi.product_description,
    oi.category_id,
    COUNT(DISTINCT oi.order_id)            AS nb_commandes,
    SUM(oi.quantity)                       AS qte_vendue,
    SUM(oi.line_total)                     AS ca_total,
    ROUND(AVG(oi.unit_price), 2)           AS prix_moyen,
    ROUND(AVG(oi.quantity), 2)             AS qte_moy_par_commande,
    RANK() OVER (ORDER BY SUM(oi.line_total) DESC) AS rang_ca
FROM   oe_ct.global_order_items oi
GROUP  BY oi.product_id, oi.product_name, oi.product_description, oi.category_id;

GRANT SELECT ON oe_ct.v_ca_par_produit TO dw_admin, oe_ro;
-- -------------------------------------------------------
-- v_ca_par_mois : CA mensuel pour les tendances temporelles
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_ca_par_mois'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- NOTE : mv_orders_global ne contient pas les colonnes calculées annee_mois,
--        annee, trimestre. On utilise des expressions TO_CHAR inline sur order_date.
--        ORDER BY retiré : interdit dans les définitions de vues Oracle.
CREATE OR REPLACE VIEW oe_ct.v_ca_par_mois AS
SELECT
    TO_CHAR(og.order_date, 'YYYY-MM')                              AS annee_mois,
    TO_CHAR(og.order_date, 'YYYY')                                 AS annee,
    TO_NUMBER(TO_CHAR(og.order_date, 'MM'))                        AS mois_num,
    TO_CHAR(og.order_date, 'Month YYYY', 'NLS_DATE_LANGUAGE=FRENCH') AS mois_libelle,
    TO_CHAR(og.order_date, 'Q')                                    AS trimestre,
    COUNT(DISTINCT og.order_id)                                    AS nb_commandes,
    COUNT(DISTINCT og.customer_id)                                 AS nb_clients,
    SUM(og.order_total)                                            AS ca_total,
    ROUND(AVG(og.order_total), 2)                                  AS panier_moyen,
    -- Variation vs mois précédent
    SUM(og.order_total) -
        LAG(SUM(og.order_total)) OVER (
            ORDER BY TO_CHAR(og.order_date, 'YYYY-MM'))            AS variation_ca,
    ROUND(
        (SUM(og.order_total) -
         LAG(SUM(og.order_total)) OVER (
             ORDER BY TO_CHAR(og.order_date, 'YYYY-MM'))) /
        NULLIF(LAG(SUM(og.order_total)) OVER (
               ORDER BY TO_CHAR(og.order_date, 'YYYY-MM')), 0) * 100,
        2
    )                                                              AS variation_pct
FROM   oe_ct.mv_orders_global og
GROUP  BY TO_CHAR(og.order_date, 'YYYY-MM'),
          TO_CHAR(og.order_date, 'YYYY'),
          TO_NUMBER(TO_CHAR(og.order_date, 'MM')),
          TO_CHAR(og.order_date, 'Month YYYY', 'NLS_DATE_LANGUAGE=FRENCH'),
          TO_CHAR(og.order_date, 'Q');

GRANT SELECT ON oe_ct.v_ca_par_mois TO dw_admin, oe_ro;
-- -------------------------------------------------------
-- v_nb_commandes_region : Comptages de commandes par région et statut
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_nb_commandes_region'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- NOTE : annee et trimestre sont calculés inline depuis order_date.
--        ORDER BY retiré : interdit dans les définitions de vues Oracle.
CREATE OR REPLACE VIEW oe_ct.v_nb_commandes_region AS
SELECT
    og.region_id,
    og.region_code,
    og.order_status,
    CASE og.order_status
        WHEN 0 THEN 'En attente'
        WHEN 1 THEN 'En cours'
        WHEN 2 THEN 'Expédiée'
        WHEN 3 THEN 'Annulée'
        WHEN 4 THEN 'Retournée'
        WHEN 5 THEN 'Livrée'
        ELSE        'Statut inconnu'
    END                                    AS statut_libelle,
    TO_CHAR(og.order_date, 'YYYY')         AS annee,
    TO_CHAR(og.order_date, 'Q')            AS trimestre,
    COUNT(DISTINCT og.order_id)            AS nb_commandes,
    SUM(og.order_total)                    AS ca_statut,
    ROUND(AVG(og.order_total), 2)          AS panier_moyen
FROM   oe_ct.mv_orders_global og
GROUP  BY og.region_id, og.region_code, og.order_status,
          TO_CHAR(og.order_date, 'YYYY'),
          TO_CHAR(og.order_date, 'Q');

GRANT SELECT ON oe_ct.v_nb_commandes_region TO dw_admin, oe_ro;
-- -------------------------------------------------------
-- v_top10_produits : Top 10 produits par chiffre d'affaires
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_top10_produits'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW oe_ct.v_top10_produits AS
SELECT *
FROM (
    SELECT
        oi.product_id,
        oi.product_name,
        oi.category_id,
        COUNT(DISTINCT oi.order_id)             AS nb_commandes,
        SUM(oi.quantity)                        AS qte_totale,
        SUM(oi.line_total)                      AS ca_total,
        ROUND(AVG(oi.unit_price), 2)            AS prix_moyen,
        RANK() OVER (ORDER BY SUM(oi.line_total) DESC) AS rang
    FROM   oe_ct.global_order_items oi
    GROUP  BY oi.product_id, oi.product_name, oi.category_id
)
WHERE rang <= 10;

GRANT SELECT ON oe_ct.v_top10_produits TO dw_admin, oe_ro;
-- -------------------------------------------------------
-- v_top10_clients : Top 10 clients par chiffre d'affaires
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_top10_clients'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW oe_ct.v_top10_clients AS
SELECT *
FROM (
    SELECT
        og.customer_id,
        gc.cust_first_name || ' ' || gc.cust_last_name AS client_nom,
        gc.city,
        gc.country_name,
        gc.region_name,
        gc.credit_limit,
        COUNT(DISTINCT og.order_id)                     AS nb_commandes,
        SUM(og.order_total)                             AS ca_total,
        ROUND(AVG(og.order_total), 2)                   AS panier_moyen,
        MIN(og.order_date)                              AS premiere_commande,
        MAX(og.order_date)                              AS derniere_commande,
        RANK() OVER (ORDER BY SUM(og.order_total) DESC) AS rang
    FROM   oe_ct.mv_orders_global og
    JOIN   oe_ct.global_customers  gc ON gc.customer_id = og.customer_id
    GROUP  BY og.customer_id,
              gc.cust_first_name, gc.cust_last_name,
              gc.city, gc.country_name, gc.region_name, gc.credit_limit
)
WHERE rang <= 10;

GRANT SELECT ON oe_ct.v_top10_clients TO dw_admin, oe_ro;
-- -------------------------------------------------------
-- v_evolution_mensuelle : Évolution CA mensuel avec cumul YTD et variation
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW oe_ct.v_evolution_mensuelle'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW oe_ct.v_evolution_mensuelle AS
SELECT
    annee_mois,
    annee,
    mois_num,
    trimestre,
    ca_mensuel,
    nb_commandes,
    panier_moyen,
    -- Cumul Year-To-Date
    SUM(ca_mensuel) OVER (
        PARTITION BY annee
        ORDER BY annee_mois
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                     AS ca_ytd,
    -- Variation mois/mois
    ca_mensuel - LAG(ca_mensuel) OVER (ORDER BY annee_mois) AS var_vs_mois_prec,
    ROUND(
        (ca_mensuel - LAG(ca_mensuel) OVER (ORDER BY annee_mois)) /
        NULLIF(LAG(ca_mensuel) OVER (ORDER BY annee_mois), 0) * 100, 2
    )                                                     AS var_pct_mois,
    -- Variation mois vs même mois année précédente (YoY)
    ca_mensuel - LAG(ca_mensuel, 12) OVER (ORDER BY annee_mois) AS var_vs_n_moins_1,
    ROUND(
        (ca_mensuel - LAG(ca_mensuel, 12) OVER (ORDER BY annee_mois)) /
        NULLIF(LAG(ca_mensuel, 12) OVER (ORDER BY annee_mois), 0) * 100, 2
    )                                                     AS var_pct_yoy
FROM (
    SELECT
        TO_CHAR(order_date, 'YYYY-MM')           AS annee_mois,
        TO_CHAR(order_date, 'YYYY')              AS annee,
        TO_NUMBER(TO_CHAR(order_date, 'MM'))     AS mois_num,
        TO_CHAR(order_date, 'Q')                 AS trimestre,
        SUM(order_total)                         AS ca_mensuel,
        COUNT(DISTINCT order_id)                 AS nb_commandes,
        ROUND(AVG(order_total), 2)               AS panier_moyen
    FROM   oe_ct.mv_orders_global
    GROUP  BY TO_CHAR(order_date, 'YYYY-MM'),
              TO_CHAR(order_date, 'YYYY'),
              TO_NUMBER(TO_CHAR(order_date, 'MM')),
              TO_CHAR(order_date, 'Q')
);

GRANT SELECT ON oe_ct.v_evolution_mensuelle TO dw_admin, oe_ro;
-- =============================================================================
-- SECTION 2 : INDICATEURS RH
-- =============================================================================

-- -------------------------------------------------------
-- v_effectif_region : Effectifs consolidés par région
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW hr_central.v_effectif_region'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW hr_central.v_effectif_region AS
SELECT
    e.region_id,
    e.region_name,
    COUNT(e.employee_id)                                    AS nb_employes,
    COUNT(DISTINCT e.department_id)                         AS nb_departements,
    COUNT(DISTINCT e.country_id)                            AS nb_pays,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 1) AS anciennete_moy,
    MIN(e.hire_date)                                        AS premiere_embauche,
    MAX(e.hire_date)                                        AS derniere_embauche,
    COUNT(e.employee_id) * 100.0 /
        NULLIF(SUM(COUNT(e.employee_id)) OVER (), 0)        AS pct_effectif_total
FROM   hr_central.global_employees e
GROUP  BY e.region_id, e.region_name;

GRANT SELECT ON hr_central.v_effectif_region TO dw_admin, hr_ro;
-- -------------------------------------------------------
-- v_effectif_departement : Effectifs par département avec hiérarchie
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW hr_central.v_effectif_departement'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW hr_central.v_effectif_departement AS
SELECT
    e.department_id,
    e.department_name,
    e.region_id,
    e.region_name,
    e.city,
    COUNT(e.employee_id)                                     AS nb_employes,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 1) AS anciennete_moy,
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 < 2
             THEN 1 ELSE 0 END)                              AS nb_moins_2_ans,
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 BETWEEN 2 AND 5
             THEN 1 ELSE 0 END)                              AS nb_2_a_5_ans,
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 > 5
             THEN 1 ELSE 0 END)                              AS nb_plus_5_ans
FROM   hr_central.global_employees e
GROUP  BY e.department_id, e.department_name,
          e.region_id, e.region_name, e.city;

GRANT SELECT ON hr_central.v_effectif_departement TO dw_admin, hr_ro;
-- -------------------------------------------------------
-- v_repartition_geographique : Répartition des employés par pays
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW hr_central.v_repartition_geographique'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW hr_central.v_repartition_geographique AS
SELECT
    e.country_id,
    e.country_name,
    e.region_id,
    e.region_name,
    e.city,
    COUNT(e.employee_id)                                     AS nb_employes,
    COUNT(DISTINCT e.department_id)                          AS nb_departements,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 1) AS anciennete_moy,
    COUNT(e.employee_id) * 100.0 /
        NULLIF(SUM(COUNT(e.employee_id)) OVER (), 0)         AS pct_total
FROM   hr_central.global_employees e
GROUP  BY e.country_id, e.country_name,
          e.region_id, e.region_name, e.city;

GRANT SELECT ON hr_central.v_repartition_geographique TO dw_admin, hr_ro;
-- -------------------------------------------------------
-- v_anciennete_moyenne : Analyse détaillée de l'ancienneté par région
-- -------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP VIEW hr_central.v_anciennete_moyenne'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE OR REPLACE VIEW hr_central.v_anciennete_moyenne AS
SELECT
    e.region_id,
    e.region_name,
    e.department_id,
    e.department_name,
    COUNT(e.employee_id)                                           AS nb_employes,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 2)      AS anciennete_moy_ans,
    ROUND(MIN(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 2)      AS anciennete_min_ans,
    ROUND(MAX(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 2)      AS anciennete_max_ans,
    ROUND(STDDEV(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12), 2)   AS ecart_type_ans,
    -- Segmentation par tranche d'ancienneté
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 < 1   THEN 1 ELSE 0 END) AS nb_moins_1an,
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 BETWEEN 1 AND 3 THEN 1 ELSE 0 END) AS nb_1_3_ans,
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 BETWEEN 3 AND 7 THEN 1 ELSE 0 END) AS nb_3_7_ans,
    SUM(CASE WHEN MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12 > 7   THEN 1 ELSE 0 END) AS nb_plus_7ans
FROM   hr_central.global_employees e
GROUP  BY e.region_id, e.region_name, e.department_id, e.department_name;

GRANT SELECT ON hr_central.v_anciennete_moyenne TO dw_admin, hr_ro;
-- =============================================================================
-- SECTION 3 : VERIFICATION DES VUES KPI
-- =============================================================================

-- Test des KPI commerciaux
SELECT 'v_ca_par_region'     AS vue_kpi, COUNT(*) AS nb_lignes FROM oe_ct.v_ca_par_region    UNION ALL
SELECT 'v_ca_par_produit',    COUNT(*) FROM oe_ct.v_ca_par_produit   UNION ALL
SELECT 'v_ca_par_mois',       COUNT(*) FROM oe_ct.v_ca_par_mois      UNION ALL
SELECT 'v_top10_produits',    COUNT(*) FROM oe_ct.v_top10_produits   UNION ALL
SELECT 'v_top10_clients',     COUNT(*) FROM oe_ct.v_top10_clients;
-- Test des KPI RH
SELECT 'v_effectif_region'        AS vue_kpi, COUNT(*) AS nb_lignes FROM hr_central.v_effectif_region        UNION ALL
SELECT 'v_effectif_departement',   COUNT(*) FROM hr_central.v_effectif_departement  UNION ALL
SELECT 'v_repartition_geographique', COUNT(*) FROM hr_central.v_repartition_geographique UNION ALL
SELECT 'v_anciennete_moyenne',     COUNT(*) FROM hr_central.v_anciennete_moyenne;
-- Aperçu du CA par région
SELECT region_code, region_libelle, nb_commandes, ca_total, pct_ca_total
FROM   oe_ct.v_ca_par_region;
-- Aperçu des effectifs par région
SELECT region_name, nb_employes, anciennete_moy, pct_effectif_total
FROM   hr_central.v_effectif_region;

SELECT 'VUES KPI CREEES AVEC SUCCES' AS statut FROM dual;
