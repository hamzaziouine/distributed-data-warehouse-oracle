-- =============================================================================
-- SCRIPT 09 : VUES GLOBALES DE RECONSTRUCTION (PDB1)
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création des vues globales dans PDB1 qui reconstruisent
--                les données complètes à partir des fragments distribués.
--                Ces vues utilisent UNION ALL pour agréger les données
--                des 3 PDBs de manière transparente.
--
--                Vues créées dans OE_CT (schéma) :
--                  GLOBAL_CUSTOMERS     : tous les clients (3 régions)
--                  GLOBAL_ORDERS        : toutes les commandes (3 régions)
--                  GLOBAL_ORDER_ITEMS   : toutes les lignes de commandes
--
--                Vues créées dans HR_CENTRAL (schéma) :
--                  GLOBAL_EMPLOYEES         : tous les employés (sans salary)
--                  GLOBAL_EMPLOYEES_FULL    : tous les employés AVEC salary
--                                            (accès restreint à DW_ADMIN)
--
--                Vues créées dans SH_CT (schéma) :
--                  GLOBAL_SALES_ENRICHED    : ventes SH avec dimensions complètes
--
-- Ordre        : Exécuter après 08-scheduler-jobs.sql
-- =============================================================================

CONNECT oe_ct/Welcome1@pdb1

-- =============================================================================
-- SECTION 1 : GLOBAL_CUSTOMERS (OE_CT)
-- Vue complète des clients sans restriction de région
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW oe_ct.global_customers';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW oe_ct.global_customers AS
-- Fragment Amérique (local PDB1)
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
    c.date_of_birth,
    c.marital_status,
    c.gender,
    c.income_level,
    co.country_name,
    r.region_id,
    r.region_name,
    'US' AS source_region
FROM   oe_us.customers_us  c
JOIN   hr.countries         co ON co.country_id = c.country_id
JOIN   hr.regions           r  ON r.region_id   = co.region_id
UNION ALL
-- Fragment Europe (DB Link → PDB2)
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
    c.date_of_birth,
    c.marital_status,
    c.gender,
    c.income_level,
    co.country_name,
    r.region_id,
    r.region_name,
    'EU' AS source_region
FROM   oe_eu.customers_eu@link_pdb2 c
JOIN   hr.countries                  co ON co.country_id = c.country_id
JOIN   hr.regions                    r  ON r.region_id   = co.region_id
UNION ALL
-- Fragment Asie-Pacifique (DB Link → PDB3)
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
    c.date_of_birth,
    c.marital_status,
    c.gender,
    c.income_level,
    co.country_name,
    r.region_id,
    r.region_name,
    'AS' AS source_region
FROM   oe_as.customers_as@link_pdb3 c
JOIN   hr.countries                  co ON co.country_id = c.country_id
JOIN   hr.regions                    r  ON r.region_id   = co.region_id;
-- Commentaire de documentation
COMMENT ON TABLE oe_ct.global_customers IS
    'Vue globale des clients de toutes régions (US+EU+AS). Utilise DB Links vers PDB2 et PDB3. Pour de meilleures performances, utiliser mv_orders_global à la place.';
-- =============================================================================
-- SECTION 2 : GLOBAL_ORDERS (OE_CT)
-- Vue complète des commandes avec enrichissement région
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW oe_ct.global_orders';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW oe_ct.global_orders AS
SELECT
    o.order_id,
    o.order_date,
    o.order_mode,
    o.customer_id,
    o.order_status,
    o.order_total,
    o.sales_rep_id,
    'US'                                    AS source_region,
    20                                      AS region_id,
    TO_CHAR(o.order_date, 'YYYY')           AS annee,
    TO_CHAR(o.order_date, 'YYYY-MM')        AS annee_mois,
    TO_CHAR(o.order_date, 'Q')              AS trimestre
FROM   oe_us.orders_us o
UNION ALL
SELECT
    o.order_id,
    o.order_date,
    o.order_mode,
    o.customer_id,
    o.order_status,
    o.order_total,
    o.sales_rep_id,
    'EU'                                    AS source_region,
    10                                      AS region_id,
    TO_CHAR(o.order_date, 'YYYY')           AS annee,
    TO_CHAR(o.order_date, 'YYYY-MM')        AS annee_mois,
    TO_CHAR(o.order_date, 'Q')              AS trimestre
FROM   oe_eu.orders_eu@link_pdb2 o
UNION ALL
SELECT
    o.order_id,
    o.order_date,
    o.order_mode,
    o.customer_id,
    o.order_status,
    o.order_total,
    o.sales_rep_id,
    'AS'                                    AS source_region,
    30                                      AS region_id,
    TO_CHAR(o.order_date, 'YYYY')           AS annee,
    TO_CHAR(o.order_date, 'YYYY-MM')        AS annee_mois,
    TO_CHAR(o.order_date, 'Q')              AS trimestre
FROM   oe_as.orders_as@link_pdb3 o;
-- =============================================================================
-- SECTION 3 : GLOBAL_ORDER_ITEMS (OE_CT)
-- Vue complète des lignes de commandes avec info produit
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW oe_ct.global_order_items';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW oe_ct.global_order_items AS
SELECT
    oi.order_id,
    oi.line_item_id,
    oi.product_id,
    oi.unit_price,
    oi.quantity,
    oi.unit_price * oi.quantity  AS line_total,
    p.product_name,
    p.product_description,
    p.category_id,
    p.list_price,
    'US'                         AS source_region
FROM   oe_us.order_items_us oi
JOIN   oe_ct.ref_products    p  ON p.product_id = oi.product_id
UNION ALL
SELECT
    oi.order_id,
    oi.line_item_id,
    oi.product_id,
    oi.unit_price,
    oi.quantity,
    oi.unit_price * oi.quantity  AS line_total,
    p.product_name,
    p.product_description,
    p.category_id,
    p.list_price,
    'EU'                         AS source_region
FROM   oe_eu.order_items_eu@link_pdb2 oi
JOIN   oe_ct.ref_products              p  ON p.product_id = oi.product_id
UNION ALL
SELECT
    oi.order_id,
    oi.line_item_id,
    oi.product_id,
    oi.unit_price,
    oi.quantity,
    oi.unit_price * oi.quantity  AS line_total,
    p.product_name,
    p.product_description,
    p.category_id,
    p.list_price,
    'AS'                         AS source_region
FROM   oe_as.order_items_as@link_pdb3 oi
JOIN   oe_ct.ref_products              p  ON p.product_id = oi.product_id;
-- =============================================================================
-- SECTION 4 : GLOBAL_EMPLOYEES (HR_CENTRAL) — SANS salary/commission
-- Vue sécurisée : accessible à tous les managers
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW hr_central.global_employees';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW hr_central.global_employees AS
-- Employés Amérique (local PDB1) — colonnes sans salary
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    e.manager_id,
    e.department_id,
    e.department_name,
    e.city,
    e.country_id,
    e.country_name,
    e.region_id,
    e.region_name,
    ROUND(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12, 1) AS anciennete_annees,
    'US' AS source_region
FROM   hr_amer.employees_amer e
UNION ALL
-- Employés Europe (DB Link → PDB2) — sans salary (déjà absent dans le fragment)
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    e.manager_id,
    e.department_id,
    e.department_name,
    e.city,
    e.country_id,
    e.country_name,
    e.region_id,
    e.region_name,
    ROUND(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12, 1) AS anciennete_annees,
    'EU' AS source_region
FROM   hr_emea.employees_emea@link_pdb2 e
UNION ALL
-- Employés Asie-Pacifique (DB Link → PDB3) — sans salary
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    e.manager_id,
    e.department_id,
    e.department_name,
    e.city,
    e.country_id,
    e.country_name,
    e.region_id,
    e.region_name,
    ROUND(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12, 1) AS anciennete_annees,
    'AS' AS source_region
FROM   hr_apac.employees_apac@link_pdb3 e;

COMMENT ON TABLE hr_central.global_employees IS
    'Vue globale employés SANS données salariales. Accessible à tous les managers. Pour accès avec salaires, utiliser GLOBAL_EMPLOYEES_FULL (DW_ADMIN only).';
-- =============================================================================
-- SECTION 5 : GLOBAL_EMPLOYEES_FULL (HR_CENTRAL) — AVEC salary/commission
-- Vue confidentielle : accès restreint à DW_ADMIN et HR_CENTRAL seulement
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW hr_central.global_employees_full';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW hr_central.global_employees_full AS
-- Source unique : HR_CENTRAL.EMPLOYEES_FULL (seule table avec salary pour toutes régions)
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    e.salary,                                                    -- Confidentiel
    e.commission_pct,                                            -- Confidentiel
    e.manager_id,
    e.department_id,
    e.department_name,
    e.city,
    e.country_id,
    e.country_name,
    e.region_id,
    e.region_name,
    ROUND(MONTHS_BETWEEN(SYSDATE, e.hire_date) / 12, 1)        AS anciennete_annees,
    e.salary * 12                                                AS salaire_annuel,
    e.salary * (1 + NVL(e.commission_pct, 0))                   AS remuneration_totale
FROM   hr_central.employees_full e;
-- Restriction d'accès : seuls DW_ADMIN et HR_CENTRAL peuvent voir cette vue
-- REVOKE enveloppé dans un bloc d'exception pour éviter ORA-01927
-- si PUBLIC n'a jamais reçu de privilège sur cette vue.
BEGIN
    EXECUTE IMMEDIATE 'REVOKE ALL ON hr_central.global_employees_full FROM PUBLIC';
EXCEPTION
    WHEN OTHERS THEN NULL;
-- ORA-01927 : rien à révoquer, on continue
END;
/
GRANT SELECT ON hr_central.global_employees_full TO dw_admin;

COMMENT ON TABLE hr_central.global_employees_full IS
    'Vue confidentielle — ACCÈS RESTREINT DW_ADMIN uniquement. Contient salary et commission_pct. Ne jamais exposer via API publique.';
-- =============================================================================
-- SECTION 6 : GLOBAL_SALES_ENRICHED (SH_CT)
-- Vue analytique SH avec toutes les dimensions enrichies
-- =============================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW sh_ct.global_sales_enriched';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW sh_ct.global_sales_enriched AS
SELECT
    s.prod_id,
    s.cust_id,
    s.time_id,
    s.channel_id,
    s.promo_id,
    s.quantity_sold,
    s.amount_sold,
    -- Dimension Temps
    t.calendar_year                     AS annee,
    t.calendar_quarter_number           AS trimestre,
    t.calendar_month_number             AS mois_num,
    t.calendar_month_desc               AS mois_desc,
    t.day_number_in_week                AS jour_semaine,
    -- Dimension Produit
    p.prod_name,
    p.prod_category,
    p.prod_subcategory,
    -- Dimension Canal
    ch.channel_desc,
    ch.channel_class,
    -- Dimension Promotion
    pr.promo_name,
    pr.promo_category,
    -- Dimension Client (géographique)
    c.country_id                        AS cust_country_id,
    co.country_name                     AS cust_country,
    co.country_region_id                 AS cust_region_id
FROM   sh.sales      s
JOIN   sh.times      t  ON t.time_id     = s.time_id
JOIN   sh.products   p  ON p.prod_id     = s.prod_id
JOIN   sh.channels   ch ON ch.channel_id = s.channel_id
JOIN   sh.promotions pr ON pr.promo_id   = s.promo_id
JOIN   sh.customers  c  ON c.cust_id     = s.cust_id
JOIN   sh.countries  co ON co.country_id = c.country_id;
-- =============================================================================
-- SECTION 6b : MISE A JOUR DES SYNONYMES VERS LES VUES GLOBALES
-- =============================================================================
-- Maintenant que global_customers existe, on met à jour les synonymes
-- qui pointaient vers des placeholders dans le script 06.

CREATE OR REPLACE SYNONYM oe_ct.customers     FOR oe_ct.global_customers;
CREATE OR REPLACE SYNONYM dw_admin.oe_customers FOR oe_ct.global_customers;
-- =============================================================================
-- SECTION 7 : GRANTS SUR LES VUES GLOBALES
-- =============================================================================

-- Grants sur les vues OE
GRANT SELECT ON oe_ct.global_customers   TO dw_admin;
GRANT SELECT ON oe_ct.global_customers   TO oe_ro;
GRANT SELECT ON oe_ct.global_orders      TO dw_admin;
GRANT SELECT ON oe_ct.global_orders      TO oe_ro;
GRANT SELECT ON oe_ct.global_order_items TO dw_admin;
GRANT SELECT ON oe_ct.global_order_items TO oe_ro;
-- Grants sur les vues HR (version restreinte)
GRANT SELECT ON hr_central.global_employees TO dw_admin;
GRANT SELECT ON hr_central.global_employees TO hr_ro;
-- global_employees_full : DW_ADMIN seulement (déjà fait ci-dessus)

-- Grants sur les vues SH
GRANT SELECT ON sh_ct.global_sales_enriched TO dw_admin;
GRANT SELECT ON sh_ct.global_sales_enriched TO sh_ct;
-- =============================================================================
-- SECTION 8 : VERIFICATION
-- =============================================================================

-- Tester les vues globales
SELECT 'GLOBAL_CUSTOMERS'    AS vue, COUNT(*) AS nb FROM oe_ct.global_customers
UNION ALL
SELECT 'GLOBAL_ORDERS',       COUNT(*) FROM oe_ct.global_orders
UNION ALL
SELECT 'GLOBAL_ORDER_ITEMS',  COUNT(*) FROM oe_ct.global_order_items
UNION ALL
SELECT 'GLOBAL_EMPLOYEES',    COUNT(*) FROM hr_central.global_employees
UNION ALL
SELECT 'GLOBAL_EMP_FULL',     COUNT(*) FROM hr_central.global_employees_full
UNION ALL
SELECT 'GLOBAL_SALES_ENRICH', COUNT(*) FROM sh_ct.global_sales_enriched;
-- Vérification de la répartition par région
SELECT source_region, COUNT(*) AS nb_clients
FROM   oe_ct.global_customers
GROUP  BY source_region
ORDER  BY source_region;

SELECT source_region, COUNT(*) AS nb_employes
FROM   hr_central.global_employees
GROUP  BY source_region
ORDER  BY source_region;

SELECT 'VUES GLOBALES CREEES AVEC SUCCES' AS statut FROM dual;
