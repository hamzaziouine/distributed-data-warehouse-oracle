-- =============================================================================
-- SCRIPT 00 : PREPARATION ET VERIFICATION DE L'ENVIRONNEMENT
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Vérification que les PDBs sont ouverts, que les schémas
--                exemples sont bien installés, et création des utilisateurs
--                en lecture seule OE_RO et HR_RO dans PDB1.
-- Ordre        : Exécuter EN PREMIER avant tout autre script
-- =============================================================================

-- =============================================================================
-- SECTION 1 : CONNEXION AU CDB ET VERIFICATION DES PDBs
-- =============================================================================

-- CONNECT sys/Welcome1@FREE AS SYSDBA

COLUMN name FORMAT A20
COLUMN open_mode FORMAT A15
COLUMN restricted FORMAT A10
SELECT name, open_mode, restricted
FROM   v$pdbs
ORDER  BY name;
-- =============================================================================
-- SECTION 2 : OUVERTURE DES PDBs SI NECESSAIRE
-- =============================================================================

BEGIN EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE pdb1 OPEN READ WRITE'; EXCEPTION WHEN OTHERS THEN IF SQLCODE != -65019 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE pdb2 OPEN READ WRITE'; EXCEPTION WHEN OTHERS THEN IF SQLCODE != -65019 THEN RAISE; END IF; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE pdb3 OPEN READ WRITE'; EXCEPTION WHEN OTHERS THEN IF SQLCODE != -65019 THEN RAISE; END IF; END;
/

-- Vérification post-ouverture
SELECT name, open_mode
FROM   v$pdbs
WHERE  name IN ('PDB1','PDB2','PDB3')
ORDER  BY name;
-- =============================================================================
-- SECTION 3 : VERIFICATION DES SERVICES LISTENER
-- =============================================================================

SELECT name, network_name, pdb
FROM   cdb_services
WHERE  pdb IN ('PDB1','PDB2','PDB3')
ORDER  BY pdb, name;
-- =============================================================================
-- SECTION 4 : VERIFICATION DES SCHEMAS EXEMPLES DANS PDB1
-- =============================================================================

ALTER SESSION SET CONTAINER = pdb1;

SELECT 'HR' AS schema_name,
       COUNT(*) AS table_count
FROM   dba_tables
WHERE  owner = 'HR'
UNION ALL
-- Vérifier la présence du schéma OE
SELECT 'OE',
       COUNT(*)
FROM   dba_tables
WHERE  owner = 'OE'
UNION ALL
SELECT 'SH',
       COUNT(*)
FROM   dba_tables
WHERE  owner = 'SH';

SELECT table_name, num_rows
FROM   dba_tables
WHERE table_name IN ('EMPLOYEES','DEPARTMENTS','LOCATIONS','COUNTRIES','REGIONS','JOBS','JOB_HISTORY')
ORDER  BY table_name;

SELECT table_name, num_rows
FROM   dba_tables
WHERE table_name IN ('CUSTOMERS','ORDERS','ORDER_ITEMS','PRODUCT_INFORMATION','WAREHOUSES','INVENTORIES')
ORDER  BY table_name;

SELECT table_name, num_rows
FROM   dba_tables
WHERE table_name IN ('SALES','PRODUCTS','CUSTOMERS','TIMES','CHANNELS','PROMOTIONS','COUNTRIES')
ORDER  BY table_name;
-- =============================================================================
-- SECTION 5 : COMPTAGES DE REFERENCE (à conserver pour les tests)
-- =============================================================================

SELECT 'HR.EMPLOYEES'    AS source, COUNT(*) AS nb FROM hr.employees   UNION ALL
SELECT 'HR.DEPARTMENTS',             COUNT(*)        FROM hr.departments UNION ALL
SELECT 'HR.LOCATIONS',               COUNT(*)        FROM hr.locations   UNION ALL
SELECT 'HR.COUNTRIES',               COUNT(*)        FROM hr.countries   UNION ALL
SELECT 'HR.REGIONS',                 COUNT(*)        FROM hr.regions;

SELECT 'OE.CUSTOMERS'         AS source, COUNT(*) AS nb FROM oe.customers         UNION ALL
SELECT 'OE.ORDERS',                       COUNT(*)       FROM oe.orders            UNION ALL
SELECT 'OE.ORDER_ITEMS',                  COUNT(*)       FROM oe.order_items       UNION ALL
SELECT 'OE.PRODUCT_INFORMATION',          COUNT(*)       FROM oe.product_information UNION ALL
SELECT 'OE.WAREHOUSES',                   COUNT(*)       FROM oe.warehouses;

SELECT 'SH.SALES'     AS source, COUNT(*) AS nb FROM sh.sales     UNION ALL
SELECT 'SH.PRODUCTS',              COUNT(*)       FROM sh.products  UNION ALL
SELECT 'SH.CUSTOMERS',             COUNT(*)       FROM sh.customers UNION ALL
SELECT 'SH.TIMES',                 COUNT(*)       FROM sh.times     UNION ALL
SELECT 'SH.CHANNELS',              COUNT(*)       FROM sh.channels;
-- =============================================================================
-- SECTION 6 : CREATION DES UTILISATEURS EN LECTURE SEULE DANS PDB1
-- =============================================================================

-- NOTE SECURITE : Le mot de passe Welcome1 est un mot de passe de démonstration
-- utilisé uniquement dans ce contexte académique / environnement de laboratoire.
-- En production, utiliser des mots de passe complexes et conformes à la politique
-- de sécurité de l'entreprise. Mot de passe réel masqué : ****

BEGIN
    FOR u IN (SELECT username FROM dba_users WHERE username IN ('OE_RO','HR_RO')) LOOP
        EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
    END LOOP;
END;
/

CREATE USER oe_ro IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;

CREATE USER hr_ro IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;

GRANT CREATE SESSION TO oe_ro;
GRANT CREATE SESSION TO hr_ro;

GRANT SELECT ON oe.customers           TO oe_ro;
GRANT SELECT ON oe.orders              TO oe_ro;
GRANT SELECT ON oe.order_items         TO oe_ro;
GRANT SELECT ON oe.product_information TO oe_ro;
GRANT SELECT ON oe.product_descriptions TO oe_ro;
GRANT SELECT ON oe.warehouses          TO oe_ro;
GRANT SELECT ON oe.inventories         TO oe_ro;

GRANT SELECT ON hr.employees    TO hr_ro;
GRANT SELECT ON hr.departments  TO hr_ro;
GRANT SELECT ON hr.locations    TO hr_ro;
GRANT SELECT ON hr.countries    TO hr_ro;
GRANT SELECT ON hr.regions      TO hr_ro;
GRANT SELECT ON hr.jobs         TO hr_ro;
GRANT SELECT ON hr.job_history  TO hr_ro;
-- =============================================================================
-- SECTION 7 : VERIFICATION FINALE
-- =============================================================================

SELECT username, account_status, default_tablespace
FROM   dba_users
WHERE  username IN ('OE_RO','HR_RO')
ORDER  BY username;
-- =============================================================================
-- SECTION 8 : VUE D'APLATISSEMENT DU TYPE OBJET CUST_ADDRESS DANS PDB1
-- =============================================================================
-- Oracle ne peut pas sérialiser les types objets via DB Link (ORA-22804).
-- Cette vue aplatit cust_address en colonnes scalaires pour permettre
-- aux fragments PDB2 et PDB3 d'accéder aux données clients via DB Link.
-- =============================================================================

ALTER SESSION SET CONTAINER = pdb1;

BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW OE.V_CUSTOMERS_FLAT';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE OR REPLACE VIEW OE.V_CUSTOMERS_FLAT AS
SELECT c.CUSTOMER_ID, c.CUST_FIRST_NAME, c.CUST_LAST_NAME, c.CUST_EMAIL,
       c.CREDIT_LIMIT, c.INCOME_LEVEL, CAST(NULL AS DATE) AS CUSTOMER_SINCE,
       c.CUST_ADDRESS.STREET_ADDRESS AS STREET_ADDRESS,
       c.CUST_ADDRESS.POSTAL_CODE    AS POSTAL_CODE,
       c.CUST_ADDRESS.CITY           AS CITY,
       c.CUST_ADDRESS.STATE_PROVINCE AS STATE_PROVINCE,
       c.CUST_ADDRESS.COUNTRY_ID     AS COUNTRY_ID,
       c.NLS_LANGUAGE, c.NLS_TERRITORY, c.ACCOUNT_MGR_ID,
       c.DATE_OF_BIRTH, c.MARITAL_STATUS, c.GENDER
FROM OE.CUSTOMERS c;
-- GRANT moved to script 01 after OE_RO is created
BEGIN
  EXECUTE IMMEDIATE 'GRANT SELECT ON OE.V_CUSTOMERS_FLAT TO OE_RO';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

SELECT 'PREPARATION TERMINEE - Environnement validé' AS statut FROM dual;
