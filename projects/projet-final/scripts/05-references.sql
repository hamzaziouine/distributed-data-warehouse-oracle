-- =============================================================================
-- SCRIPT 05 : REPLICATION DES TABLES DE REFERENCE
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Réplication des tables de référence (petites tables stables)
--                vers tous les PDBs pour éviter les DB Links sur chaque jointure
--                et améliorer les performances des requêtes locales.
--
--                Tables répliquées :
--                  REGIONS, COUNTRIES, LOCATIONS, DEPARTMENTS, JOBS,
--                  PRODUCT_INFORMATION
--
--                Stratégie : copie complète (READ-ONLY) dans chaque PDB.
--                Les mises à jour sont gérées par des jobs DBMS_SCHEDULER
--                (script 08) qui re-synchronisent toutes les 5 minutes.
--
-- Ordre        : Exécuter après 04-fragmentation-hr.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : REPLICATION DANS PDB2 (Europe)
-- =============================================================================

CONNECT oe_eu/Welcome1@pdb2

-- Nettoyage idempotent des tables de référence PDB2
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('REF_REGIONS','REF_COUNTRIES','REF_LOCATIONS',
                                 'REF_DEPARTMENTS','REF_JOBS','REF_PRODUCTS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE oe_eu.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('REF_REGIONS','REF_COUNTRIES','REF_LOCATIONS',
                                 'REF_DEPARTMENTS','REF_JOBS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE hr_emea.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- REF_REGIONS dans OE_EU (PDB2)
-- -------------------------------------------------------
CREATE TABLE oe_eu.ref_regions AS
SELECT * FROM hr.regions@link_pdb1;

ALTER TABLE oe_eu.ref_regions ADD CONSTRAINT pk_ref_regions_eu PRIMARY KEY (region_id);
-- -------------------------------------------------------
-- REF_COUNTRIES dans OE_EU (PDB2)
-- -------------------------------------------------------
CREATE TABLE oe_eu.ref_countries AS
SELECT * FROM hr.countries@link_pdb1;

ALTER TABLE oe_eu.ref_countries ADD CONSTRAINT pk_ref_countries_eu PRIMARY KEY (country_id);
-- -------------------------------------------------------
-- REF_LOCATIONS dans OE_EU (PDB2)
-- -------------------------------------------------------
CREATE TABLE oe_eu.ref_locations AS
SELECT * FROM hr.locations@link_pdb1;

ALTER TABLE oe_eu.ref_locations ADD CONSTRAINT pk_ref_locations_eu PRIMARY KEY (location_id);
-- -------------------------------------------------------
-- REF_DEPARTMENTS dans OE_EU (PDB2)
-- -------------------------------------------------------
CREATE TABLE oe_eu.ref_departments AS
SELECT * FROM hr.departments@link_pdb1;

ALTER TABLE oe_eu.ref_departments ADD CONSTRAINT pk_ref_departments_eu PRIMARY KEY (department_id);
-- -------------------------------------------------------
-- REF_JOBS dans OE_EU (PDB2)
-- -------------------------------------------------------
CREATE TABLE oe_eu.ref_jobs AS
SELECT * FROM hr.jobs@link_pdb1;

ALTER TABLE oe_eu.ref_jobs ADD CONSTRAINT pk_ref_jobs_eu PRIMARY KEY (job_id);
-- -------------------------------------------------------
-- REF_PRODUCTS dans OE_EU (PDB2) - Product Information
-- -------------------------------------------------------
CREATE TABLE oe_eu.ref_products AS
SELECT
    product_id,
    product_name,
    product_description,
    category_id,
    weight_class,
    warranty_period,
    supplier_id,
    product_status,
    list_price,
    min_price,
    catalog_url
FROM oe.product_information@link_pdb1;

ALTER TABLE oe_eu.ref_products ADD CONSTRAINT pk_ref_products_eu PRIMARY KEY (product_id);
-- -------------------------------------------------------
-- Références HR_EMEA dans PDB2
-- -------------------------------------------------------
CREATE TABLE hr_emea.ref_regions AS
SELECT * FROM hr.regions@link_pdb1;
ALTER TABLE hr_emea.ref_regions ADD CONSTRAINT pk_ref_reg_emea PRIMARY KEY (region_id);

CREATE TABLE hr_emea.ref_countries AS
SELECT * FROM hr.countries@link_pdb1;
ALTER TABLE hr_emea.ref_countries ADD CONSTRAINT pk_ref_co_emea PRIMARY KEY (country_id);

CREATE TABLE hr_emea.ref_locations AS
SELECT * FROM hr.locations@link_pdb1;
ALTER TABLE hr_emea.ref_locations ADD CONSTRAINT pk_ref_loc_emea PRIMARY KEY (location_id);

CREATE TABLE hr_emea.ref_departments AS
SELECT * FROM hr.departments@link_pdb1;
ALTER TABLE hr_emea.ref_departments ADD CONSTRAINT pk_ref_dept_emea PRIMARY KEY (department_id);

CREATE TABLE hr_emea.ref_jobs AS
SELECT * FROM hr.jobs@link_pdb1;
ALTER TABLE hr_emea.ref_jobs ADD CONSTRAINT pk_ref_jobs_emea PRIMARY KEY (job_id);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('OE_EU');
    DBMS_STATS.GATHER_SCHEMA_STATS('HR_EMEA');
END;
/

-- =============================================================================
-- SECTION 2 : REPLICATION DANS PDB3 (Asie-Pacifique)
-- =============================================================================

CONNECT oe_as/Welcome1@pdb3

-- Nettoyage idempotent PDB3
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('REF_REGIONS','REF_COUNTRIES','REF_LOCATIONS',
                                 'REF_DEPARTMENTS','REF_JOBS','REF_PRODUCTS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE oe_as.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('REF_REGIONS','REF_COUNTRIES','REF_LOCATIONS',
                                 'REF_DEPARTMENTS','REF_JOBS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE hr_apac.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- REF_REGIONS dans OE_AS (PDB3)
-- -------------------------------------------------------
CREATE TABLE oe_as.ref_regions AS
SELECT * FROM hr.regions@link_pdb1;
ALTER TABLE oe_as.ref_regions ADD CONSTRAINT pk_ref_regions_as PRIMARY KEY (region_id);
-- -------------------------------------------------------
-- REF_COUNTRIES dans OE_AS (PDB3)
-- -------------------------------------------------------
CREATE TABLE oe_as.ref_countries AS
SELECT * FROM hr.countries@link_pdb1;
ALTER TABLE oe_as.ref_countries ADD CONSTRAINT pk_ref_countries_as PRIMARY KEY (country_id);
-- -------------------------------------------------------
-- REF_LOCATIONS dans OE_AS (PDB3)
-- -------------------------------------------------------
CREATE TABLE oe_as.ref_locations AS
SELECT * FROM hr.locations@link_pdb1;
ALTER TABLE oe_as.ref_locations ADD CONSTRAINT pk_ref_locations_as PRIMARY KEY (location_id);
-- -------------------------------------------------------
-- REF_DEPARTMENTS dans OE_AS (PDB3)
-- -------------------------------------------------------
CREATE TABLE oe_as.ref_departments AS
SELECT * FROM hr.departments@link_pdb1;
ALTER TABLE oe_as.ref_departments ADD CONSTRAINT pk_ref_departments_as PRIMARY KEY (department_id);
-- -------------------------------------------------------
-- REF_JOBS dans OE_AS (PDB3)
-- -------------------------------------------------------
CREATE TABLE oe_as.ref_jobs AS
SELECT * FROM hr.jobs@link_pdb1;
ALTER TABLE oe_as.ref_jobs ADD CONSTRAINT pk_ref_jobs_as PRIMARY KEY (job_id);
-- -------------------------------------------------------
-- REF_PRODUCTS dans OE_AS (PDB3)
-- -------------------------------------------------------
CREATE TABLE oe_as.ref_products AS
SELECT
    product_id,
    product_name,
    product_description,
    category_id,
    weight_class,
    warranty_period,
    supplier_id,
    product_status,
    list_price,
    min_price,
    catalog_url
FROM oe.product_information@link_pdb1;
ALTER TABLE oe_as.ref_products ADD CONSTRAINT pk_ref_products_as PRIMARY KEY (product_id);
-- -------------------------------------------------------
-- Références HR_APAC dans PDB3
-- -------------------------------------------------------
CREATE TABLE hr_apac.ref_regions AS
SELECT * FROM hr.regions@link_pdb1;
ALTER TABLE hr_apac.ref_regions ADD CONSTRAINT pk_ref_reg_apac PRIMARY KEY (region_id);

CREATE TABLE hr_apac.ref_countries AS
SELECT * FROM hr.countries@link_pdb1;
ALTER TABLE hr_apac.ref_countries ADD CONSTRAINT pk_ref_co_apac PRIMARY KEY (country_id);

CREATE TABLE hr_apac.ref_locations AS
SELECT * FROM hr.locations@link_pdb1;
ALTER TABLE hr_apac.ref_locations ADD CONSTRAINT pk_ref_loc_apac PRIMARY KEY (location_id);

CREATE TABLE hr_apac.ref_departments AS
SELECT * FROM hr.departments@link_pdb1;
ALTER TABLE hr_apac.ref_departments ADD CONSTRAINT pk_ref_dept_apac PRIMARY KEY (department_id);

CREATE TABLE hr_apac.ref_jobs AS
SELECT * FROM hr.jobs@link_pdb1;
ALTER TABLE hr_apac.ref_jobs ADD CONSTRAINT pk_ref_jobs_apac PRIMARY KEY (job_id);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('OE_AS');
    DBMS_STATS.GATHER_SCHEMA_STATS('HR_APAC');
END;
/

-- =============================================================================
-- SECTION 3 : TABLES DE REFERENCE LOCALES DANS PDB1 (pour OE_CT et HR_CENTRAL)
-- =============================================================================

CONNECT oe_ct/Welcome1@pdb1

-- OE_CT dispose déjà d'un accès direct aux schémas HR et OE natifs dans PDB1.
-- On crée quand même des copies locales pour la cohérence des synonymes.

BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('REF_REGIONS','REF_COUNTRIES','REF_LOCATIONS',
                                 'REF_DEPARTMENTS','REF_JOBS','REF_PRODUCTS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE oe_ct.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

CREATE TABLE oe_ct.ref_regions     AS SELECT * FROM hr.regions;
CREATE TABLE oe_ct.ref_countries   AS SELECT * FROM hr.countries;
CREATE TABLE oe_ct.ref_locations   AS SELECT * FROM hr.locations;
CREATE TABLE oe_ct.ref_departments AS SELECT * FROM hr.departments;
CREATE TABLE oe_ct.ref_jobs        AS SELECT * FROM hr.jobs;
CREATE TABLE oe_ct.ref_products    AS
    SELECT product_id, product_name, product_description,
           category_id, weight_class, warranty_period,
           supplier_id, product_status, list_price, min_price, catalog_url
    FROM   oe.product_information;

ALTER TABLE oe_ct.ref_regions     ADD CONSTRAINT pk_ref_reg_ct   PRIMARY KEY (region_id);
ALTER TABLE oe_ct.ref_countries   ADD CONSTRAINT pk_ref_co_ct    PRIMARY KEY (country_id);
ALTER TABLE oe_ct.ref_locations   ADD CONSTRAINT pk_ref_loc_ct   PRIMARY KEY (location_id);
ALTER TABLE oe_ct.ref_departments ADD CONSTRAINT pk_ref_dept_ct  PRIMARY KEY (department_id);
ALTER TABLE oe_ct.ref_jobs        ADD CONSTRAINT pk_ref_jobs_ct  PRIMARY KEY (job_id);
ALTER TABLE oe_ct.ref_products    ADD CONSTRAINT pk_ref_prod_ct  PRIMARY KEY (product_id);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('OE_CT');
END;
/

-- =============================================================================
-- SECTION 4 : VERIFICATION
-- =============================================================================

CONNECT oe_ct/Welcome1@pdb1

SELECT 'PDB1 REF_REGIONS'   AS table_ref, COUNT(*) AS nb FROM oe_ct.ref_regions
UNION ALL
SELECT 'PDB2 REF_REGIONS',  COUNT(*) FROM oe_eu.ref_regions@link_pdb2
UNION ALL
SELECT 'PDB3 REF_REGIONS',  COUNT(*) FROM oe_as.ref_regions@link_pdb3
UNION ALL
SELECT 'Source HR.REGIONS',  COUNT(*) FROM hr.regions;

SELECT 'PDB1 REF_COUNTRIES'   AS table_ref, COUNT(*) AS nb FROM oe_ct.ref_countries
UNION ALL
SELECT 'PDB2 REF_COUNTRIES',  COUNT(*) FROM oe_eu.ref_countries@link_pdb2
UNION ALL
SELECT 'PDB3 REF_COUNTRIES',  COUNT(*) FROM oe_as.ref_countries@link_pdb3
UNION ALL
SELECT 'Source HR.COUNTRIES', COUNT(*) FROM hr.countries;

SELECT 'TABLES DE REFERENCE REPLIQUEES AVEC SUCCES' AS statut FROM dual;
