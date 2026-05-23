-- =============================================================================
-- SCRIPT 06 : CREATION DES SYNONYMES POUR LA TRANSPARENCE APPLICATIVE
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création de synonymes PUBLIC et privés dans chaque PDB
--                pour assurer la transparence de localisation.
--
--                Objectif : les applications continuent d'utiliser les noms
--                standardisés (HR.EMPLOYEES, OE.CUSTOMERS, SH.SALES) sans
--                connaître la fragmentation sous-jacente.
--
--                Stratégie par PDB :
--                  PDB1 : synonymes → fragments locaux OE_US, HR_AMER,
--                                     HR_CENTRAL (avec sécurité salary),
--                                     SH natif
--                  PDB2 : synonymes → fragments locaux OE_EU, HR_EMEA,
--                                     tables de référence
--                  PDB3 : synonymes → fragments locaux OE_AS, HR_APAC,
--                                     tables de référence
--
-- Ordre        : Exécuter après 05-references.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : SYNONYMES DANS PDB1
-- =============================================================================

CONNECT oe_us/Welcome1@pdb1

-- Supprimer synonymes existants si re-exécution
BEGIN
    FOR s IN (SELECT synonym_name FROM all_synonyms
              WHERE synonym_name IN (
                  'CUSTOMERS','ORDERS','ORDER_ITEMS','WAREHOUSES','INVENTORIES',
                  'EMPLOYEES','DEPARTMENTS','LOCATIONS','COUNTRIES','REGIONS',
                  'JOBS','JOB_HISTORY','PRODUCTS','SALES'
              ) AND owner = 'PUBLIC') LOOP
        BEGIN EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM ' || s.synonym_name;
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Synonymes PUBLIC dans PDB1 → fragments locaux
-- (les vues globales du script 09 remplaceront certains)
-- -------------------------------------------------------

-- OE : synonymes vers le fragment américain (région locale de PDB1)
CREATE OR REPLACE SYNONYM customers    FOR oe_us.customers_us;
CREATE OR REPLACE SYNONYM orders       FOR oe_us.orders_us;
CREATE OR REPLACE SYNONYM order_items  FOR oe_us.order_items_us;
CREATE OR REPLACE SYNONYM warehouses   FOR oe_us.warehouses_us;
CREATE OR REPLACE SYNONYM inventories  FOR oe_us.inventories_us;
-- HR : synonymes vers fragment américain complet (avec salary)
CREATE OR REPLACE SYNONYM employees    FOR hr_amer.employees_amer;
CREATE OR REPLACE SYNONYM departments  FOR hr.departments;
CREATE OR REPLACE SYNONYM locations    FOR hr.locations;
CREATE OR REPLACE SYNONYM countries    FOR hr.countries;
CREATE OR REPLACE SYNONYM regions      FOR hr.regions;
CREATE OR REPLACE SYNONYM jobs         FOR hr.jobs;
CREATE OR REPLACE SYNONYM job_history  FOR hr.job_history;
-- SH : synonymes vers les tables SH natives (PDB1)
CREATE OR REPLACE SYNONYM sales        FOR sh.sales;
CREATE OR REPLACE SYNONYM products     FOR sh.products;
CREATE OR REPLACE SYNONYM channels     FOR sh.channels;
CREATE OR REPLACE SYNONYM promotions   FOR sh.promotions;
CREATE OR REPLACE SYNONYM times        FOR sh.times;
-- -------------------------------------------------------
-- Synonymes privés pour OE_CT (vue centralisée, toutes régions)
-- OE_CT.CUSTOMERS est un synonyme vers CUSTOMERS_US (fragment US local).
-- Après l'exécution du script 09, ce synonyme peut être mis à jour pour
-- pointer vers OE_CT.GLOBAL_CUSTOMERS si une vue globale est souhaitée.
-- NOTE : OE_CT.GLOBAL_CUSTOMERS est créé dans le script 09 (exécution différée).
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM oe_ct.customers   FOR oe_us.customers_us;
CREATE OR REPLACE SYNONYM oe_ct.regions     FOR oe_ct.ref_regions;
CREATE OR REPLACE SYNONYM oe_ct.countries   FOR oe_ct.ref_countries;
CREATE OR REPLACE SYNONYM oe_ct.locations   FOR oe_ct.ref_locations;
CREATE OR REPLACE SYNONYM oe_ct.departments FOR oe_ct.ref_departments;
CREATE OR REPLACE SYNONYM oe_ct.jobs        FOR oe_ct.ref_jobs;
CREATE OR REPLACE SYNONYM oe_ct.products    FOR oe_ct.ref_products;
-- -------------------------------------------------------
-- Synonymes privés pour HR_CENTRAL (accès complet avec salary)
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM hr_central.employees    FOR hr_central.employees_full;
CREATE OR REPLACE SYNONYM hr_central.departments  FOR hr.departments;
CREATE OR REPLACE SYNONYM hr_central.locations    FOR hr.locations;
CREATE OR REPLACE SYNONYM hr_central.countries    FOR hr.countries;
CREATE OR REPLACE SYNONYM hr_central.regions      FOR hr.regions;
CREATE OR REPLACE SYNONYM hr_central.jobs         FOR hr.jobs;
CREATE OR REPLACE SYNONYM hr_central.job_history  FOR hr_central.job_history_full;
-- -------------------------------------------------------
-- Synonymes privés pour HR_AMER
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM hr_amer.employees   FOR hr_amer.employees_amer;
CREATE OR REPLACE SYNONYM hr_amer.departments FOR hr.departments;
CREATE OR REPLACE SYNONYM hr_amer.locations   FOR hr.locations;
CREATE OR REPLACE SYNONYM hr_amer.countries   FOR hr.countries;
CREATE OR REPLACE SYNONYM hr_amer.regions     FOR hr.regions;
CREATE OR REPLACE SYNONYM hr_amer.jobs        FOR hr.jobs;
CREATE OR REPLACE SYNONYM hr_amer.job_history FOR hr_amer.job_history_amer;
-- -------------------------------------------------------
-- Synonymes privés pour DW_ADMIN (accès complet)
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM dw_admin.hr_employees   FOR hr_central.employees_full;
-- dw_admin.oe_customers pointe vers oe_ct.global_customers créé dans le script 09.
-- Ce synonyme est créé ici comme placeholder vers customers_us ; après l'exécution
-- du script 09, mettre à jour avec : CREATE OR REPLACE SYNONYM dw_admin.oe_customers FOR oe_ct.global_customers;
CREATE OR REPLACE SYNONYM dw_admin.oe_customers   FOR oe_us.customers_us;
CREATE OR REPLACE SYNONYM dw_admin.sh_sales       FOR sh.sales;
-- =============================================================================
-- SECTION 2 : SYNONYMES DANS PDB2 (Europe)
-- =============================================================================

CONNECT oe_eu/Welcome1@pdb2

-- Supprimer synonymes existants
BEGIN
    FOR s IN (SELECT synonym_name FROM user_synonyms WHERE synonym_name IN (
                  'CUSTOMERS','ORDERS','ORDER_ITEMS','WAREHOUSES','INVENTORIES',
                  'EMPLOYEES','DEPARTMENTS','LOCATIONS','COUNTRIES','REGIONS',
                  'JOBS','JOB_HISTORY','PRODUCTS'
              )) LOOP
        EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM ' || s.synonym_name;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Synonymes PUBLIC dans PDB2 → fragments locaux EU
-- -------------------------------------------------------

-- OE EU : synonymes vers le fragment européen local
CREATE OR REPLACE SYNONYM customers   FOR oe_eu.customers_eu;
CREATE OR REPLACE SYNONYM orders      FOR oe_eu.orders_eu;
CREATE OR REPLACE SYNONYM order_items FOR oe_eu.order_items_eu;
CREATE OR REPLACE SYNONYM warehouses  FOR oe_eu.warehouses_eu;
CREATE OR REPLACE SYNONYM inventories FOR oe_eu.inventories_eu;
-- HR EU : synonymes vers fragment EMEA RESTREINT (sans salary)
CREATE OR REPLACE SYNONYM employees   FOR hr_emea.employees_emea;
CREATE OR REPLACE SYNONYM departments FOR hr_emea.ref_departments;
CREATE OR REPLACE SYNONYM locations   FOR hr_emea.ref_locations;
CREATE OR REPLACE SYNONYM countries   FOR hr_emea.ref_countries;
CREATE OR REPLACE SYNONYM regions     FOR hr_emea.ref_regions;
CREATE OR REPLACE SYNONYM jobs        FOR hr_emea.ref_jobs;
CREATE OR REPLACE SYNONYM job_history FOR hr_emea.job_history_emea;
-- Tables de référence produits
CREATE OR REPLACE SYNONYM products    FOR oe_eu.ref_products;
-- -------------------------------------------------------
-- Synonymes privés pour OE_EU
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM oe_eu.customers   FOR oe_eu.customers_eu;
CREATE OR REPLACE SYNONYM oe_eu.orders      FOR oe_eu.orders_eu;
CREATE OR REPLACE SYNONYM oe_eu.order_items FOR oe_eu.order_items_eu;
CREATE OR REPLACE SYNONYM oe_eu.warehouses  FOR oe_eu.warehouses_eu;
CREATE OR REPLACE SYNONYM oe_eu.inventories FOR oe_eu.inventories_eu;
CREATE OR REPLACE SYNONYM oe_eu.regions     FOR oe_eu.ref_regions;
CREATE OR REPLACE SYNONYM oe_eu.countries   FOR oe_eu.ref_countries;
CREATE OR REPLACE SYNONYM oe_eu.locations   FOR oe_eu.ref_locations;
CREATE OR REPLACE SYNONYM oe_eu.departments FOR oe_eu.ref_departments;
CREATE OR REPLACE SYNONYM oe_eu.products    FOR oe_eu.ref_products;
-- -------------------------------------------------------
-- Synonymes privés pour HR_EMEA
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM hr_emea.employees   FOR hr_emea.employees_emea;
CREATE OR REPLACE SYNONYM hr_emea.regions     FOR hr_emea.ref_regions;
CREATE OR REPLACE SYNONYM hr_emea.countries   FOR hr_emea.ref_countries;
CREATE OR REPLACE SYNONYM hr_emea.locations   FOR hr_emea.ref_locations;
CREATE OR REPLACE SYNONYM hr_emea.departments FOR hr_emea.ref_departments;
CREATE OR REPLACE SYNONYM hr_emea.jobs        FOR hr_emea.ref_jobs;
-- =============================================================================
-- SECTION 3 : SYNONYMES DANS PDB3 (Asie-Pacifique)
-- =============================================================================

CONNECT oe_as/Welcome1@pdb3

-- Supprimer synonymes existants
BEGIN
    FOR s IN (SELECT synonym_name FROM user_synonyms WHERE synonym_name IN (
                  'CUSTOMERS','ORDERS','ORDER_ITEMS','WAREHOUSES','INVENTORIES',
                  'EMPLOYEES','DEPARTMENTS','LOCATIONS','COUNTRIES','REGIONS',
                  'JOBS','JOB_HISTORY','PRODUCTS'
              )) LOOP
        EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM ' || s.synonym_name;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Synonymes PUBLIC dans PDB3 → fragments locaux AS
-- -------------------------------------------------------

CREATE OR REPLACE SYNONYM customers   FOR oe_as.customers_as;
CREATE OR REPLACE SYNONYM orders      FOR oe_as.orders_as;
CREATE OR REPLACE SYNONYM order_items FOR oe_as.order_items_as;
CREATE OR REPLACE SYNONYM warehouses  FOR oe_as.warehouses_as;
CREATE OR REPLACE SYNONYM inventories FOR oe_as.inventories_as;
-- HR APAC : synonymes vers fragment APAC RESTREINT (sans salary)
CREATE OR REPLACE SYNONYM employees   FOR hr_apac.employees_apac;
CREATE OR REPLACE SYNONYM departments FOR hr_apac.ref_departments;
CREATE OR REPLACE SYNONYM locations   FOR hr_apac.ref_locations;
CREATE OR REPLACE SYNONYM countries   FOR hr_apac.ref_countries;
CREATE OR REPLACE SYNONYM regions     FOR hr_apac.ref_regions;
CREATE OR REPLACE SYNONYM jobs        FOR hr_apac.ref_jobs;
CREATE OR REPLACE SYNONYM job_history FOR hr_apac.job_history_apac;
CREATE OR REPLACE SYNONYM products    FOR oe_as.ref_products;
-- -------------------------------------------------------
-- Synonymes privés pour OE_AS
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM oe_as.customers   FOR oe_as.customers_as;
CREATE OR REPLACE SYNONYM oe_as.orders      FOR oe_as.orders_as;
CREATE OR REPLACE SYNONYM oe_as.order_items FOR oe_as.order_items_as;
CREATE OR REPLACE SYNONYM oe_as.warehouses  FOR oe_as.warehouses_as;
CREATE OR REPLACE SYNONYM oe_as.inventories FOR oe_as.inventories_as;
CREATE OR REPLACE SYNONYM oe_as.regions     FOR oe_as.ref_regions;
CREATE OR REPLACE SYNONYM oe_as.countries   FOR oe_as.ref_countries;
CREATE OR REPLACE SYNONYM oe_as.locations   FOR oe_as.ref_locations;
CREATE OR REPLACE SYNONYM oe_as.departments FOR oe_as.ref_departments;
CREATE OR REPLACE SYNONYM oe_as.products    FOR oe_as.ref_products;
-- -------------------------------------------------------
-- Synonymes privés pour HR_APAC
-- -------------------------------------------------------
CREATE OR REPLACE SYNONYM hr_apac.employees   FOR hr_apac.employees_apac;
CREATE OR REPLACE SYNONYM hr_apac.regions     FOR hr_apac.ref_regions;
CREATE OR REPLACE SYNONYM hr_apac.countries   FOR hr_apac.ref_countries;
CREATE OR REPLACE SYNONYM hr_apac.locations   FOR hr_apac.ref_locations;
CREATE OR REPLACE SYNONYM hr_apac.departments FOR hr_apac.ref_departments;
CREATE OR REPLACE SYNONYM hr_apac.jobs        FOR hr_apac.ref_jobs;
-- =============================================================================
-- SECTION 4 : VERIFICATION DES SYNONYMES
-- =============================================================================

CONNECT dw_admin/Welcome1@pdb1
SELECT synonym_name, table_owner, table_name
FROM   user_synonyms WHERE synonym_name IN ('CUSTOMERS','ORDERS','EMPLOYEES','SALES','PRODUCTS')
ORDER  BY synonym_name;

CONNECT oe_eu/Welcome1@pdb2
SELECT synonym_name, table_owner, table_name
FROM   user_synonyms WHERE synonym_name IN ('CUSTOMERS','ORDERS','EMPLOYEES','PRODUCTS')
ORDER  BY synonym_name;

CONNECT oe_as/Welcome1@pdb3
SELECT synonym_name, table_owner, table_name
FROM   user_synonyms WHERE synonym_name IN ('CUSTOMERS','ORDERS','EMPLOYEES','PRODUCTS')
ORDER  BY synonym_name;

SELECT 'SYNONYMES CREES - TRANSPARENCE APPLICATIVE ACTIVEE' AS statut FROM dual;
