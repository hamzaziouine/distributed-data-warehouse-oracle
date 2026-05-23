-- =============================================================================
-- SCRIPT 01 - CRÉATION DES UTILISATEURS RÉGIONAUX
-- =============================================================================
-- Description : Ce script crée les utilisateurs régionaux dans chaque PDB :
--               - OE_EU  dans PDB2 (région Europe)
--               - OE_AS  dans PDB3 (région Asie)
--               - OE_US  dans PDB1 (région Amérique du Nord)
--               - DW_CENTRAL dans PDB1 (entrepôt de données central, consolidation)
-- Exécution   : En tant que SYSDBA depuis le CDB root
-- NOTE        : Les GRANTs sur OE_US.CUSTOMERS_US etc. sont dans 03-fragmentation-oe.sql
--               car ces tables n'existent pas encore à ce stade.
-- =============================================================================

-- =============================================================================
-- SECTION 1 : PDB2 — Utilisateur OE_EU (Europe)
-- =============================================================================
ALTER SESSION SET CONTAINER = PDB2;

BEGIN
    EXECUTE IMMEDIATE 'DROP USER OE_EU CASCADE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;
END;
/

CREATE USER OE_EU
    IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 100M ON USERS;

GRANT CREATE SESSION          TO OE_EU;
GRANT CREATE TABLE            TO OE_EU;
GRANT CREATE VIEW             TO OE_EU;
GRANT CREATE DATABASE LINK    TO OE_EU;
GRANT CREATE MATERIALIZED VIEW TO OE_EU;
GRANT CREATE SYNONYM          TO OE_EU;

SELECT 'OE_EU créé dans PDB2' AS statut FROM DUAL;

-- =============================================================================
-- SECTION 2 : PDB3 — Utilisateur OE_AS (Asie)
-- =============================================================================
ALTER SESSION SET CONTAINER = PDB3;

BEGIN
    EXECUTE IMMEDIATE 'DROP USER OE_AS CASCADE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;
END;
/

CREATE USER OE_AS
    IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 100M ON USERS;

GRANT CREATE SESSION          TO OE_AS;
GRANT CREATE TABLE            TO OE_AS;
GRANT CREATE VIEW             TO OE_AS;
GRANT CREATE DATABASE LINK    TO OE_AS;
GRANT CREATE MATERIALIZED VIEW TO OE_AS;
GRANT CREATE SYNONYM          TO OE_AS;

SELECT 'OE_AS créé dans PDB3' AS statut FROM DUAL;

-- =============================================================================
-- SECTION 3 : PDB1 — Utilisateur OE_US (Amérique du Nord)
-- =============================================================================
ALTER SESSION SET CONTAINER = PDB1;

BEGIN
    EXECUTE IMMEDIATE 'DROP USER OE_US CASCADE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;
END;
/

CREATE USER OE_US
    IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 200M ON USERS;

GRANT CREATE SESSION          TO OE_US;
GRANT CREATE TABLE            TO OE_US;
GRANT CREATE VIEW             TO OE_US;
GRANT CREATE DATABASE LINK    TO OE_US;
GRANT CREATE MATERIALIZED VIEW TO OE_US;
GRANT CREATE SYNONYM          TO OE_US;

-- SELECT sur les schémas sources (OE_US est local dans PDB1, pas de DB Link)
GRANT SELECT ON OE.CUSTOMERS    TO OE_US;
GRANT SELECT ON OE.ORDERS       TO OE_US;
GRANT SELECT ON OE.ORDER_ITEMS  TO OE_US;
GRANT SELECT ON OE.WAREHOUSES   TO OE_US;
GRANT SELECT ON OE.INVENTORIES  TO OE_US;
GRANT SELECT ON HR.REGIONS      TO OE_US;
GRANT SELECT ON HR.COUNTRIES    TO OE_US;
GRANT SELECT ON HR.LOCATIONS    TO OE_US;

SELECT 'OE_US créé dans PDB1' AS statut FROM DUAL;

-- =============================================================================
-- SECTION 4 : PDB1 — Utilisateur DW_CENTRAL (entrepôt de données central)
-- =============================================================================
BEGIN
    EXECUTE IMMEDIATE 'DROP USER DW_CENTRAL CASCADE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;
END;
/

CREATE USER DW_CENTRAL
    IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 200M ON USERS;

GRANT CREATE SESSION          TO DW_CENTRAL;
GRANT CREATE TABLE            TO DW_CENTRAL;
GRANT CREATE VIEW             TO DW_CENTRAL;
GRANT CREATE DATABASE LINK    TO DW_CENTRAL;
GRANT CREATE MATERIALIZED VIEW TO DW_CENTRAL;
GRANT CREATE SYNONYM          TO DW_CENTRAL;
GRANT CREATE JOB              TO DW_CENTRAL;
-- requis par ENABLE QUERY REWRITE sur les MVs
GRANT QUERY REWRITE           TO DW_CENTRAL;
GRANT SELECT ON HR.REGIONS    TO DW_CENTRAL;
GRANT SELECT ON HR.COUNTRIES  TO DW_CENTRAL;
GRANT SELECT ON HR.LOCATIONS  TO DW_CENTRAL;
GRANT SELECT ON OE.PRODUCT_INFORMATION TO DW_CENTRAL;
GRANT SELECT ON OE.PRODUCT_DESCRIPTIONS TO DW_CENTRAL;

-- NOTE : Les GRANTs sur OE_US.CUSTOMERS_US, OE_US.ORDERS_US, etc. sont accordés
--        à la fin du script 03-fragmentation-oe.sql, une fois les tables créées.

SELECT 'DW_CENTRAL créé dans PDB1' AS statut FROM DUAL;


COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 01
-- =============================================================================
