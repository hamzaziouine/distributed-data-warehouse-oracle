-- =============================================================================
-- SCRIPT 07 : CREATION DES VUES MATERIALISEES (MATERIALIZED VIEWS)
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création des vues matérialisées pour améliorer les performances
--                des requêtes distribuées en précalculant et stockant localement
--                les données fréquemment consultées.
--
--                MVs créées :
--                  PDB2 : mv_customers_eu    (clients EU répliqués dans PDB2)
--                  PDB3 : mv_customers_as    (clients AS répliqués dans PDB3)
--                  PDB1 : mv_headcount_region (effectifs consolidés par région)
--                  PDB1 : mv_sales_summary    (résumé ventes par produit/période)
--                  PDB1 : mv_orders_global    (commandes consolidées toutes régions)
--                  PDB1 : mv_revenue_region   (CA par région précalculé)
--
--                Stratégie de rafraîchissement :
--                  - BUILD IMMEDIATE : données disponibles dès la création
--                  - REFRESH COMPLETE : recalcul total à chaque refresh
--                  - ON DEMAND : déclenchement par DBMS_SCHEDULER (script 08)
--                  - Fréquence : toutes les 5 minutes
--
-- Ordre        : Exécuter après 06-synonymes.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : MV_CUSTOMERS_EU DANS PDB2
-- Réplication des clients européens depuis PDB1 pour accès local rapide
-- =============================================================================

CONNECT oe_eu/Welcome1@pdb2

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW oe_eu.mv_customers_eu';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Log de MV sur la table source (nécessaire pour FAST refresh futur)
-- Note : le log est créé dans PDB1 côté source
-- Pour COMPLETE refresh, pas besoin de log

CREATE MATERIALIZED VIEW oe_eu.mv_customers_eu
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    c.customer_id,
    c.cust_first_name,
    c.cust_last_name,
    c.credit_limit,
    c.cust_email,
    c.street_address,
    c.postal_code,
    c.city,
    c.state_province,
    c.country_id,
    c.account_mgr_id,
    co.country_name,
    r.region_id,
    r.region_name
FROM   oe_eu.customers_eu    c
JOIN   oe_eu.ref_countries   co ON co.country_id = c.country_id
JOIN   oe_eu.ref_regions     r  ON r.region_id   = co.region_id
WHERE  r.region_id IN (10, 50);
-- Index sur la MV pour accélérer les jointures
CREATE INDEX oe_eu.idx_mv_cust_eu_cid  ON oe_eu.mv_customers_eu (customer_id);
CREATE INDEX oe_eu.idx_mv_cust_eu_co   ON oe_eu.mv_customers_eu (country_id);
-- =============================================================================
-- SECTION 2 : MV_CUSTOMERS_AS DANS PDB3
-- =============================================================================

CONNECT oe_as/Welcome1@pdb3

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW oe_as.mv_customers_as';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE MATERIALIZED VIEW oe_as.mv_customers_as
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    c.customer_id,
    c.cust_first_name,
    c.cust_last_name,
    c.credit_limit,
    c.cust_email,
    c.street_address,
    c.postal_code,
    c.city,
    c.state_province,
    c.country_id,
    c.account_mgr_id,
    co.country_name,
    r.region_id,
    r.region_name
FROM   oe_as.customers_as    c
JOIN   oe_as.ref_countries   co ON co.country_id = c.country_id
JOIN   oe_as.ref_regions     r  ON r.region_id   = co.region_id
WHERE  r.region_id = 30;

CREATE INDEX oe_as.idx_mv_cust_as_cid ON oe_as.mv_customers_as (customer_id);
CREATE INDEX oe_as.idx_mv_cust_as_co  ON oe_as.mv_customers_as (country_id);
-- =============================================================================
-- SECTION 3 : MV_HEADCOUNT_REGION DANS PDB1
-- Effectifs consolidés par région — évite les DB Links à chaque rapport RH
-- =============================================================================

CONNECT hr_central/Welcome1@pdb1

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW hr_central.mv_headcount_region';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE MATERIALIZED VIEW hr_central.mv_headcount_region
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
-- Région Amérique (données locales PDB1)
SELECT
    r.region_id,
    r.region_name,
    co.country_id,
    co.country_name,
    d.department_id,
    d.department_name,
    COUNT(e.employee_id)                                     AS nb_employes,
    AVG(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12)           AS anciennete_moy_annees,
    MIN(e.hire_date)                                         AS premiere_embauche,
    MAX(e.hire_date)                                         AS derniere_embauche
FROM   hr_central.employees_full e
JOIN   hr.departments            d  ON d.department_id = e.department_id
JOIN   hr.locations              l  ON l.location_id   = d.location_id
JOIN   hr.countries              co ON co.country_id   = l.country_id
JOIN   hr.regions                r  ON r.region_id     = co.region_id
GROUP  BY r.region_id, r.region_name, co.country_id, co.country_name,
          d.department_id, d.department_name;

CREATE INDEX hr_central.idx_mv_hc_region ON hr_central.mv_headcount_region (region_id);
CREATE INDEX hr_central.idx_mv_hc_dept   ON hr_central.mv_headcount_region (department_id);
-- =============================================================================
-- SECTION 4 : MV_SALES_SUMMARY DANS PDB1
-- Résumé des ventes SH préagrégé pour les tableaux de bord
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW sh_ct.mv_sales_summary';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE MATERIALIZED VIEW sh_ct.mv_sales_summary
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    t.calendar_year                           AS annee,
    t.calendar_quarter_number                 AS trimestre,
    t.calendar_month_number                   AS mois,
    t.calendar_month_desc                     AS mois_desc,
    ch.channel_id,
    ch.channel_desc,
    p.prod_id,
    p.prod_name,
    p.prod_category,
    COUNT(s.quantity_sold)                    AS nb_transactions,
    SUM(s.quantity_sold)                      AS qte_totale,
    SUM(s.amount_sold)                        AS ca_total,
    AVG(s.amount_sold)                        AS ca_moyen,
    MIN(s.amount_sold)                        AS ca_min,
    MAX(s.amount_sold)                        AS ca_max
FROM   sh.sales      s
JOIN   sh.times      t  ON t.time_id    = s.time_id
JOIN   sh.channels   ch ON ch.channel_id = s.channel_id
JOIN   sh.products   p  ON p.prod_id    = s.prod_id
GROUP  BY
    t.calendar_year, t.calendar_quarter_number, t.calendar_month_number,
    t.calendar_month_desc, ch.channel_id, ch.channel_desc,
    p.prod_id, p.prod_name, p.prod_category;

CREATE INDEX sh_ct.idx_mv_ss_year    ON sh_ct.mv_sales_summary (annee);
CREATE INDEX sh_ct.idx_mv_ss_channel ON sh_ct.mv_sales_summary (channel_id);
CREATE INDEX sh_ct.idx_mv_ss_prod    ON sh_ct.mv_sales_summary (prod_id);
-- =============================================================================
-- SECTION 5 : MV_ORDERS_GLOBAL DANS PDB1
-- Commandes consolidées de toutes les régions (UNION ALL via DB Links)
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW oe_ct.mv_orders_global';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- NOTE : ENABLE QUERY REWRITE ne fonctionne pas pour les MVs qui référencent
--        des tables distantes via DB Link. Oracle ne peut pas garantir la
--        fraîcheur des données distantes pour la réécriture automatique.
--        QUERY REWRITE est conservé pour les parties locales (US).
CREATE MATERIALIZED VIEW oe_ct.mv_orders_global
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
-- Commandes Amérique (locales)
SELECT
    o.order_id,
    o.order_date,
    o.order_mode,
    o.customer_id,
    o.order_status,
    o.order_total,
    o.sales_rep_id,
    'US' AS region_code,
    20   AS region_id
FROM   oe_us.orders_us o
UNION ALL
-- Commandes Europe (via DB Link PDB2)
-- La région réelle est dérivée du client : EU contient region_id IN (10, 50)
-- (Europe + Moyen-Orient/Afrique). On joint avec les données clients locales
-- pour obtenir le region_id exact plutôt que de hardcoder region_id = 1.
SELECT
    o.order_id,
    o.order_date,
    o.order_mode,
    o.customer_id,
    o.order_status,
    o.order_total,
    o.sales_rep_id,
    'EU'          AS region_code,
    NVL(
        (SELECT r.region_id
         FROM   oe_eu.customers_eu@link_pdb2 c2
         JOIN   hr.countries co ON co.country_id = c2.country_id
         JOIN   hr.locations  l ON l.country_id  = co.country_id
         JOIN   hr.regions    r ON r.region_id = co.region_id
         WHERE  c2.customer_id = o.customer_id
         AND    ROWNUM = 1),
        10
    )             AS region_id
FROM   oe_eu.orders_eu@link_pdb2 o
UNION ALL
-- Commandes Asie-Pacifique (via DB Link PDB3)
SELECT
    o.order_id,
    o.order_date,
    o.order_mode,
    o.customer_id,
    o.order_status,
    o.order_total,
    o.sales_rep_id,
    'AS' AS region_code,
    30   AS region_id
FROM   oe_as.orders_as@link_pdb3 o;

CREATE INDEX oe_ct.idx_mv_og_date   ON oe_ct.mv_orders_global (order_date);
CREATE INDEX oe_ct.idx_mv_og_cust   ON oe_ct.mv_orders_global (customer_id);
CREATE INDEX oe_ct.idx_mv_og_region ON oe_ct.mv_orders_global (region_id);
-- =============================================================================
-- SECTION 6 : MV_REVENUE_REGION DANS PDB1
-- Chiffre d'affaires précalculé par région et par mois
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW oe_ct.mv_revenue_region';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE MATERIALIZED VIEW oe_ct.mv_revenue_region
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    og.region_id,
    og.region_code,
    TRUNC(og.order_date, 'MM')        AS mois_debut,
    TO_CHAR(og.order_date, 'YYYY-MM') AS mois_label,
    COUNT(DISTINCT og.order_id)       AS nb_commandes,
    COUNT(DISTINCT og.customer_id)    AS nb_clients,
    SUM(og.order_total)               AS ca_total,
    AVG(og.order_total)               AS panier_moyen,
    MIN(og.order_total)               AS commande_min,
    MAX(og.order_total)               AS commande_max
FROM   oe_ct.mv_orders_global og
GROUP  BY og.region_id, og.region_code,
          TRUNC(og.order_date, 'MM'), TO_CHAR(og.order_date, 'YYYY-MM');

CREATE INDEX oe_ct.idx_mv_rr_region ON oe_ct.mv_revenue_region (region_id);
CREATE INDEX oe_ct.idx_mv_rr_mois   ON oe_ct.mv_revenue_region (mois_debut);
-- =============================================================================
-- SECTION 7 : VERIFICATION DES MVs CREEES
-- =============================================================================

CONNECT oe_ct/Welcome1@pdb1

SELECT owner, mview_name, last_refresh_date, staleness, compile_state
FROM   user_mviews
WHERE  owner IN ('OE_CT','HR_CENTRAL','SH_CT')
ORDER  BY owner, mview_name;

SELECT 'mv_orders_global'   AS mv_name, COUNT(*) AS nb_lignes FROM oe_ct.mv_orders_global
UNION ALL
SELECT 'mv_revenue_region',  COUNT(*) FROM oe_ct.mv_revenue_region
UNION ALL
SELECT 'mv_headcount_region', COUNT(*) FROM hr_central.mv_headcount_region
UNION ALL
SELECT 'mv_sales_summary',    COUNT(*) FROM sh_ct.mv_sales_summary;

CONNECT oe_eu/Welcome1@pdb2
SELECT owner, mview_name, last_refresh_date, staleness
FROM   user_mviews ORDER  BY mview_name;

CONNECT oe_as/Welcome1@pdb3
SELECT owner, mview_name, last_refresh_date, staleness
FROM   user_mviews ORDER  BY mview_name;

SELECT 'VUES MATERIALISEES CREEES AVEC SUCCES' AS statut FROM dual;
