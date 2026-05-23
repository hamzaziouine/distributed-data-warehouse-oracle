-- =============================================================================
-- SCRIPT 01 : CREATION DES UTILISATEURS ET PRIVILEGES
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création de tous les utilisateurs dans les 3 PDBs avec
--                les privilèges nécessaires à la fragmentation distribuée.
-- Ordre        : Exécuter après 00-preparation.sql
-- Connexion    : sys/Welcome1@FREE AS SYSDBA
-- =============================================================================

-- =============================================================================
-- SECTION 1 : UTILISATEURS DANS PDB1 (Central + US + SH)
-- =============================================================================

ALTER SESSION SET CONTAINER = pdb1;
-- Kill any sessions holding old users + drop their scheduler jobs first
BEGIN
    FOR s IN (
        SELECT sid, serial# FROM v$session
        WHERE username IN ('OE_US','OE_CT','HR_CENTRAL','HR_AMER','SH_CT','DW_ADMIN','OE_RO','HR_RO')
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial# || ''' IMMEDIATE';
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
    -- Drop old scheduler jobs that may hold sessions
    FOR j IN (
        SELECT owner, job_name FROM dba_scheduler_jobs
        WHERE owner IN ('OE_US','OE_CT','HR_CENTRAL','HR_AMER','SH_CT','DW_ADMIN')
    ) LOOP
        BEGIN
            DBMS_SCHEDULER.DROP_JOB(j.owner||'.'||j.job_name, force => TRUE);
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/
-- Nettoyage idempotent des utilisateurs PDB1
BEGIN
    FOR u IN (
        SELECT username FROM dba_users
        WHERE  username IN ('OE_US','OE_CT','HR_CENTRAL','HR_AMER','SH_CT','DW_ADMIN')
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- OE_US : Fragment OE region Amérique (region_id = 20)
-- -------------------------------------------------------
CREATE USER oe_us IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION        TO oe_us;
GRANT CREATE TABLE          TO oe_us;
GRANT CREATE VIEW           TO oe_us;
GRANT CREATE MATERIALIZED VIEW TO oe_us;
GRANT CREATE DATABASE LINK  TO oe_us;
GRANT CREATE SYNONYM        TO oe_us;
GRANT CREATE PUBLIC SYNONYM TO oe_us;
GRANT DROP PUBLIC SYNONYM TO oe_us;
GRANT CREATE ANY SYNONYM TO oe_us;
GRANT COMMENT ANY TABLE TO oe_us;
GRANT CREATE JOB            TO oe_us;
GRANT ANALYZE ANY TO oe_us;
GRANT SELECT ANY TABLE      TO oe_us;
GRANT SELECT ON oe.customers            TO oe_us WITH GRANT OPTION;
GRANT SELECT ON oe.orders               TO oe_us WITH GRANT OPTION;
GRANT SELECT ON oe.order_items          TO oe_us WITH GRANT OPTION;
GRANT SELECT ON oe.product_information  TO oe_us WITH GRANT OPTION;
GRANT SELECT ON oe.warehouses           TO oe_us WITH GRANT OPTION;
GRANT SELECT ON oe.inventories          TO oe_us WITH GRANT OPTION;
GRANT SELECT ON hr.countries            TO oe_us WITH GRANT OPTION;
GRANT SELECT ON hr.regions              TO oe_us WITH GRANT OPTION;
GRANT SELECT ON hr.locations            TO oe_us WITH GRANT OPTION;

GRANT EXECUTE ON oe.cust_address_typ TO oe_us;
-- -------------------------------------------------------
-- OE_CT : Fragment OE Central (toutes régions - vue globale)
-- -------------------------------------------------------
CREATE USER oe_ct IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO oe_ct;
GRANT CREATE TABLE             TO oe_ct;
GRANT CREATE ANY TABLE         TO oe_ct;
GRANT DROP ANY TABLE           TO oe_ct;
GRANT ALTER ANY TABLE          TO oe_ct;
GRANT CREATE ANY INDEX         TO oe_ct;
GRANT CREATE ANY VIEW          TO oe_ct;
GRANT CREATE ANY MATERIALIZED VIEW TO oe_ct;
GRANT INSERT ANY TABLE         TO oe_ct;
GRANT UPDATE ANY TABLE         TO oe_ct;
GRANT CREATE VIEW              TO oe_ct;
GRANT CREATE MATERIALIZED VIEW TO oe_ct;
GRANT CREATE DATABASE LINK     TO oe_ct;
GRANT CREATE SYNONYM           TO oe_ct;
GRANT CREATE ANY SYNONYM TO oe_ct;
GRANT COMMENT ANY TABLE TO oe_ct;
GRANT CREATE PUBLIC SYNONYM TO oe_ct;
GRANT DROP PUBLIC SYNONYM TO oe_ct;
GRANT CREATE JOB               TO oe_ct;
GRANT GRANT ANY OBJECT PRIVILEGE TO oe_ct;
GRANT ANALYZE ANY TO oe_ct;
GRANT SELECT ANY TABLE         TO oe_ct;
GRANT SELECT ON oe.customers            TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe.orders               TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe.order_items          TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe.product_information  TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe.warehouses           TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON oe.inventories          TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON hr.countries            TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON hr.regions              TO oe_ct WITH GRANT OPTION;
GRANT SELECT ON hr.locations            TO oe_ct WITH GRANT OPTION;

GRANT EXECUTE ON oe.cust_address_typ TO oe_ct;
-- -------------------------------------------------------
-- HR_CENTRAL : HR complet (toutes données, salary inclus)
-- -------------------------------------------------------
CREATE USER hr_central IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO hr_central;
GRANT CREATE TABLE             TO hr_central;
GRANT CREATE ANY TABLE         TO hr_central;
GRANT DROP ANY TABLE           TO hr_central;
GRANT ALTER ANY TABLE          TO hr_central;
GRANT CREATE ANY INDEX         TO hr_central;
GRANT CREATE VIEW              TO hr_central;
GRANT CREATE ANY VIEW          TO hr_central;
GRANT CREATE MATERIALIZED VIEW TO hr_central;
GRANT CREATE ANY MATERIALIZED VIEW TO hr_central;
GRANT CREATE DATABASE LINK     TO hr_central;
GRANT CREATE SYNONYM           TO hr_central;
GRANT CREATE PUBLIC SYNONYM TO hr_central;
GRANT DROP PUBLIC SYNONYM TO hr_central;
GRANT CREATE ANY SYNONYM TO hr_central;
GRANT COMMENT ANY TABLE TO hr_central;
GRANT CREATE JOB               TO hr_central;
GRANT GRANT ANY OBJECT PRIVILEGE TO hr_central;
GRANT ANALYZE ANY TO hr_central;
GRANT SELECT ANY TABLE         TO hr_central;
GRANT INSERT ANY TABLE         TO hr_central;
GRANT UPDATE ANY TABLE         TO hr_central;
GRANT SELECT ON hr.employees    TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr.departments  TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr.locations    TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr.countries    TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr.regions      TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr.jobs         TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr.job_history  TO hr_central WITH GRANT OPTION;
-- -------------------------------------------------------
-- HR_AMER : Fragment HR Amérique (region_id = 20, données complètes)
-- -------------------------------------------------------
CREATE USER hr_amer IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO hr_amer;
GRANT CREATE TABLE             TO hr_amer;
GRANT CREATE ANY TABLE         TO hr_amer;
GRANT DROP ANY TABLE           TO hr_amer;
GRANT ALTER ANY TABLE          TO hr_amer;
GRANT CREATE ANY INDEX         TO hr_amer;
GRANT CREATE ANY VIEW          TO hr_amer;
GRANT CREATE ANY MATERIALIZED VIEW TO hr_amer;
GRANT INSERT ANY TABLE         TO hr_amer;
GRANT UPDATE ANY TABLE         TO hr_amer;
GRANT SELECT ANY TABLE         TO hr_amer;
GRANT ANALYZE ANY              TO hr_amer;
GRANT CREATE VIEW              TO hr_amer;
GRANT CREATE MATERIALIZED VIEW TO hr_amer;
GRANT CREATE DATABASE LINK     TO hr_amer;
GRANT CREATE SYNONYM           TO hr_amer;
GRANT CREATE ANY SYNONYM TO hr_amer;
GRANT DROP ANY SYNONYM TO hr_amer;
GRANT COMMENT ANY TABLE TO hr_amer;
GRANT CREATE PUBLIC SYNONYM TO hr_amer;
GRANT DROP PUBLIC SYNONYM TO hr_amer;
GRANT CREATE JOB               TO hr_amer;
GRANT SELECT ON hr.employees    TO hr_amer WITH GRANT OPTION;
GRANT SELECT ON hr.departments  TO hr_amer WITH GRANT OPTION;
GRANT SELECT ON hr.locations    TO hr_amer WITH GRANT OPTION;
GRANT SELECT ON hr.countries    TO hr_amer WITH GRANT OPTION;
GRANT SELECT ON hr.regions      TO hr_amer WITH GRANT OPTION;
GRANT SELECT ON hr.jobs         TO hr_amer WITH GRANT OPTION;
GRANT SELECT ON hr.job_history  TO hr_amer WITH GRANT OPTION;
-- -------------------------------------------------------
-- SH_CT : Schéma analytique SH Central
-- -------------------------------------------------------
CREATE USER sh_ct IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO sh_ct;
GRANT CREATE TABLE             TO sh_ct;
GRANT CREATE ANY TABLE         TO sh_ct;
GRANT DROP ANY TABLE           TO sh_ct;
GRANT ALTER ANY TABLE          TO sh_ct;
GRANT CREATE ANY INDEX         TO sh_ct;
GRANT CREATE ANY VIEW          TO sh_ct;
GRANT CREATE ANY MATERIALIZED VIEW TO sh_ct;
GRANT INSERT ANY TABLE         TO sh_ct;
GRANT UPDATE ANY TABLE         TO sh_ct;
GRANT CREATE VIEW              TO sh_ct;
GRANT CREATE MATERIALIZED VIEW TO sh_ct;
GRANT CREATE DATABASE LINK     TO sh_ct;
GRANT CREATE SYNONYM           TO sh_ct;
GRANT CREATE PUBLIC SYNONYM TO sh_ct;
GRANT DROP PUBLIC SYNONYM TO sh_ct;
GRANT CREATE ANY SYNONYM TO sh_ct;
GRANT CREATE JOB               TO sh_ct;
GRANT GRANT ANY OBJECT PRIVILEGE TO sh_ct;
GRANT ANALYZE ANY TO sh_ct;
GRANT SELECT ANY TABLE         TO sh_ct;
GRANT SELECT ON sh.sales        TO sh_ct WITH GRANT OPTION;
GRANT SELECT ON sh.products     TO sh_ct WITH GRANT OPTION;
GRANT SELECT ON sh.customers    TO sh_ct WITH GRANT OPTION;
GRANT SELECT ON sh.times        TO sh_ct WITH GRANT OPTION;
GRANT SELECT ON sh.channels     TO sh_ct WITH GRANT OPTION;
GRANT SELECT ON sh.promotions   TO sh_ct WITH GRANT OPTION;
GRANT SELECT ON sh.countries    TO sh_ct WITH GRANT OPTION;
-- -------------------------------------------------------
-- DW_ADMIN : Administrateur du Data Warehouse (tous droits)
-- -------------------------------------------------------
CREATE USER dw_admin IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO dw_admin;
GRANT ANALYZE ANY TO dw_admin;
GRANT ANALYZE ANY DICTIONARY TO dw_admin;
GRANT CREATE TABLE             TO dw_admin;
GRANT CREATE VIEW              TO dw_admin;
GRANT CREATE MATERIALIZED VIEW TO dw_admin;
GRANT CREATE DATABASE LINK     TO dw_admin;
GRANT CREATE SYNONYM           TO dw_admin;
GRANT CREATE PUBLIC SYNONYM TO dw_admin;
GRANT DROP PUBLIC SYNONYM TO dw_admin;
GRANT CREATE ANY SYNONYM TO dw_admin;
GRANT CREATE JOB               TO dw_admin;
GRANT GRANT ANY OBJECT PRIVILEGE TO dw_admin;
GRANT SELECT ANY TABLE         TO dw_admin;
GRANT CREATE ANY TABLE         TO dw_admin;
GRANT CREATE ANY VIEW          TO dw_admin;
GRANT CREATE ANY MATERIALIZED VIEW TO dw_admin;
GRANT CREATE ANY SYNONYM       TO dw_admin;
GRANT DROP ANY TABLE           TO dw_admin;
GRANT DROP ANY VIEW            TO dw_admin;
GRANT ALTER ANY TABLE          TO dw_admin;
GRANT EXECUTE ON dbms_scheduler TO dw_admin;
GRANT MANAGE SCHEDULER         TO dw_admin;
GRANT ADMINISTER DATABASE TRIGGER TO dw_admin;
-- =============================================================================
-- SECTION 2 : UTILISATEURS DANS PDB2 (Europe / EMEA)
-- =============================================================================

ALTER SESSION SET CONTAINER = pdb2;
-- Kill sessions + drop jobs first
BEGIN
    FOR s IN (
        SELECT sid, serial# FROM v$session
        WHERE username IN ('OE_EU','HR_EMEA')
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial# || ''' IMMEDIATE';
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
    FOR j IN (
        SELECT owner, job_name FROM dba_scheduler_jobs
        WHERE owner IN ('OE_EU','HR_EMEA')
    ) LOOP
        BEGIN
            DBMS_SCHEDULER.DROP_JOB(j.owner||'.'||j.job_name, force => TRUE);
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/
BEGIN
    FOR u IN (
        SELECT username FROM dba_users
        WHERE  username IN ('OE_EU','HR_EMEA')
    ) LOOP
        BEGIN EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- OE_EU : Fragment OE Europe (region_id IN (10, 50))
-- -------------------------------------------------------
CREATE USER oe_eu IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO oe_eu;
GRANT CREATE TABLE             TO oe_eu;
GRANT CREATE ANY TABLE         TO oe_eu;
GRANT DROP ANY TABLE           TO oe_eu;
GRANT ALTER ANY TABLE          TO oe_eu;
GRANT CREATE ANY INDEX         TO oe_eu;
GRANT CREATE ANY VIEW          TO oe_eu;
GRANT CREATE ANY MATERIALIZED VIEW TO oe_eu;
GRANT INSERT ANY TABLE         TO oe_eu;
GRANT UPDATE ANY TABLE         TO oe_eu;
GRANT SELECT ANY TABLE         TO oe_eu;
GRANT ANALYZE ANY              TO oe_eu;
GRANT CREATE VIEW              TO oe_eu;
GRANT CREATE MATERIALIZED VIEW TO oe_eu;
GRANT CREATE DATABASE LINK     TO oe_eu;
GRANT CREATE SYNONYM           TO oe_eu;
GRANT CREATE ANY SYNONYM TO oe_eu;
GRANT DROP ANY SYNONYM TO oe_eu;
GRANT COMMENT ANY TABLE TO oe_eu;
GRANT CREATE PUBLIC SYNONYM TO oe_eu;
GRANT DROP PUBLIC SYNONYM TO oe_eu;
GRANT CREATE JOB               TO oe_eu;
-- -------------------------------------------------------
-- HR_EMEA : Fragment HR Europe/Afrique (RESTREINT - pas salary)
-- -------------------------------------------------------
CREATE USER hr_emea IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO hr_emea;
GRANT CREATE TABLE             TO hr_emea;
GRANT CREATE ANY TABLE         TO hr_emea;
GRANT DROP ANY TABLE           TO hr_emea;
GRANT ALTER ANY TABLE          TO hr_emea;
GRANT CREATE ANY INDEX         TO hr_emea;
GRANT CREATE ANY VIEW          TO hr_emea;
GRANT CREATE ANY MATERIALIZED VIEW TO hr_emea;
GRANT INSERT ANY TABLE         TO hr_emea;
GRANT UPDATE ANY TABLE         TO hr_emea;
GRANT SELECT ANY TABLE         TO hr_emea;
GRANT ANALYZE ANY              TO hr_emea;
GRANT CREATE VIEW              TO hr_emea;
GRANT CREATE MATERIALIZED VIEW TO hr_emea;
GRANT CREATE DATABASE LINK     TO hr_emea;
GRANT CREATE SYNONYM           TO hr_emea;
GRANT CREATE ANY SYNONYM TO hr_emea;
GRANT DROP ANY SYNONYM TO hr_emea;
GRANT COMMENT ANY TABLE TO hr_emea;
GRANT CREATE PUBLIC SYNONYM TO hr_emea;
GRANT DROP PUBLIC SYNONYM TO hr_emea;
GRANT CREATE JOB               TO hr_emea;
-- =============================================================================
-- SECTION 3 : UTILISATEURS DANS PDB3 (Asie-Pacifique)
-- =============================================================================

ALTER SESSION SET CONTAINER = pdb3;
-- Kill sessions + drop jobs first
BEGIN
    FOR s IN (
        SELECT sid, serial# FROM v$session
        WHERE username IN ('OE_AS','HR_APAC')
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial# || ''' IMMEDIATE';
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
    FOR j IN (
        SELECT owner, job_name FROM dba_scheduler_jobs
        WHERE owner IN ('OE_AS','HR_APAC')
    ) LOOP
        BEGIN
            DBMS_SCHEDULER.DROP_JOB(j.owner||'.'||j.job_name, force => TRUE);
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/
BEGIN
    FOR u IN (
        SELECT username FROM dba_users
        WHERE  username IN ('OE_AS','HR_APAC')
    ) LOOP
        BEGIN EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
        EXCEPTION WHEN OTHERS THEN NULL; END;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- OE_AS : Fragment OE Asie-Pacifique (region_id = 30)
-- -------------------------------------------------------
CREATE USER oe_as IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO oe_as;
GRANT CREATE TABLE             TO oe_as;
GRANT CREATE ANY TABLE         TO oe_as;
GRANT DROP ANY TABLE           TO oe_as;
GRANT ALTER ANY TABLE          TO oe_as;
GRANT CREATE ANY INDEX         TO oe_as;
GRANT CREATE ANY VIEW          TO oe_as;
GRANT CREATE ANY MATERIALIZED VIEW TO oe_as;
GRANT INSERT ANY TABLE         TO oe_as;
GRANT UPDATE ANY TABLE         TO oe_as;
GRANT SELECT ANY TABLE         TO oe_as;
GRANT ANALYZE ANY              TO oe_as;
GRANT CREATE VIEW              TO oe_as;
GRANT CREATE MATERIALIZED VIEW TO oe_as;
GRANT CREATE DATABASE LINK     TO oe_as;
GRANT CREATE SYNONYM           TO oe_as;
GRANT CREATE ANY SYNONYM TO oe_as;
GRANT DROP ANY SYNONYM TO oe_as;
GRANT COMMENT ANY TABLE TO oe_as;
GRANT CREATE PUBLIC SYNONYM TO oe_as;
GRANT DROP PUBLIC SYNONYM TO oe_as;
GRANT CREATE JOB               TO oe_as;
-- -------------------------------------------------------
-- HR_APAC : Fragment HR Asie-Pacifique (RESTREINT - pas salary)
-- -------------------------------------------------------
CREATE USER hr_apac IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CREATE SESSION           TO hr_apac;
GRANT CREATE TABLE             TO hr_apac;
GRANT CREATE ANY TABLE         TO hr_apac;
GRANT DROP ANY TABLE           TO hr_apac;
GRANT ALTER ANY TABLE          TO hr_apac;
GRANT CREATE ANY INDEX         TO hr_apac;
GRANT CREATE ANY VIEW          TO hr_apac;
GRANT CREATE ANY MATERIALIZED VIEW TO hr_apac;
GRANT INSERT ANY TABLE         TO hr_apac;
GRANT UPDATE ANY TABLE         TO hr_apac;
GRANT SELECT ANY TABLE         TO hr_apac;
GRANT ANALYZE ANY              TO hr_apac;
GRANT CREATE VIEW              TO hr_apac;
GRANT CREATE MATERIALIZED VIEW TO hr_apac;
GRANT CREATE DATABASE LINK     TO hr_apac;
GRANT CREATE SYNONYM           TO hr_apac;
GRANT CREATE ANY SYNONYM TO hr_apac;
GRANT DROP ANY SYNONYM TO hr_apac;
GRANT COMMENT ANY TABLE TO hr_apac;
GRANT CREATE PUBLIC SYNONYM TO hr_apac;
GRANT DROP PUBLIC SYNONYM TO hr_apac;
GRANT CREATE JOB               TO hr_apac;
-- =============================================================================
-- SECTION 4 : VERIFICATION FINALE
-- =============================================================================

ALTER SESSION SET CONTAINER = pdb1;
SELECT username, account_status, default_tablespace
FROM   dba_users
WHERE  username IN ('OE_US','OE_CT','HR_CENTRAL','HR_AMER','SH_CT','DW_ADMIN')
ORDER  BY username;

ALTER SESSION SET CONTAINER = pdb2;
SELECT username, account_status
FROM   dba_users
WHERE  username IN ('OE_EU','HR_EMEA')
ORDER  BY username;

ALTER SESSION SET CONTAINER = pdb3;
SELECT username, account_status
FROM   dba_users
WHERE  username IN ('OE_AS','HR_APAC')
ORDER  BY username;

SELECT 'UTILISATEURS CREES AVEC SUCCES' AS statut FROM dual;
