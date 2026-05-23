-- =============================================================================
-- SCRIPT 00 - PRÉPARATION : Création de l'utilisateur OE_RO (lecture seule)
--             et vue de aplatissement OE.V_CUSTOMERS_FLAT dans PDB1
-- =============================================================================
-- Description : Ce script crée un utilisateur OE_RO en lecture seule dans PDB1.
--               Cet utilisateur sera utilisé par les DB Links depuis PDB2 et PDB3
--               pour accéder aux données sources OE et HR sans risque d'écriture.
--               Il crée également la vue V_CUSTOMERS_FLAT qui extrait les champs
--               scalaires du type objet CUST_ADDRESS_TYP, évitant l'erreur
--               ORA-22804 lors des accès via DB Link depuis PDB2 et PDB3.
-- Exécution   : En tant que SYSDBA sur PDB1
--               sqlplus / as sysdba  (depuis le CDB root)
--               ALTER SESSION SET CONTAINER = PDB1;
-- Prérequis   : PDB1 ouvert, schémas OE et HR installés
-- =============================================================================

-- Connexion à PDB1 depuis le CDB root
ALTER SESSION SET CONTAINER = PDB1;

-- =============================================================================
-- SECTION 1 : Nettoyage préalable (si l'utilisateur existe déjà)
-- =============================================================================
BEGIN
    EXECUTE IMMEDIATE 'DROP USER OE_RO CASCADE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;
        DBMS_OUTPUT.PUT_LINE('INFO : Utilisateur OE_RO inexistant, création en cours...');
END;
/

-- =============================================================================
-- SECTION 2 : Création de l'utilisateur OE_RO
-- =============================================================================
CREATE USER OE_RO
    IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 50M ON USERS;

GRANT CREATE SESSION TO OE_RO;

-- =============================================================================
-- SECTION 3 : Droits de lecture sur OE et HR
-- =============================================================================
GRANT SELECT ON OE.CUSTOMERS           TO OE_RO;
GRANT SELECT ON OE.ORDERS              TO OE_RO;
GRANT SELECT ON OE.ORDER_ITEMS         TO OE_RO;
GRANT SELECT ON OE.PRODUCT_INFORMATION TO OE_RO;
GRANT SELECT ON OE.PRODUCT_DESCRIPTIONS TO OE_RO;
GRANT SELECT ON OE.INVENTORIES         TO OE_RO;
GRANT SELECT ON OE.WAREHOUSES          TO OE_RO;

GRANT SELECT ON HR.COUNTRIES   TO OE_RO;
GRANT SELECT ON HR.REGIONS     TO OE_RO;
GRANT SELECT ON HR.LOCATIONS   TO OE_RO;
GRANT SELECT ON HR.EMPLOYEES   TO OE_RO;
GRANT SELECT ON HR.DEPARTMENTS TO OE_RO;

-- =============================================================================
-- SECTION 4 : Vue V_CUSTOMERS_FLAT (aplatissement de CUST_ADDRESS_TYP)
-- =============================================================================
-- Nécessaire car les types objets Oracle ne traversent pas les DB Links (ORA-22804).
-- Les scripts 03 (PDB2, PDB3) utilisent cette vue au lieu de OE.CUSTOMERS@LNK_PDB1.
CREATE OR REPLACE VIEW OE.V_CUSTOMERS_FLAT AS
SELECT
    c.CUSTOMER_ID,
    c.CUST_FIRST_NAME,
    c.CUST_LAST_NAME,
    c.CUST_EMAIL,
    c.CREDIT_LIMIT,
    c.INCOME_LEVEL,
    CAST(NULL AS DATE)              AS CUSTOMER_SINCE,
    c.CUST_ADDRESS.STREET_ADDRESS   AS STREET_ADDRESS,
    c.CUST_ADDRESS.POSTAL_CODE      AS POSTAL_CODE,
    c.CUST_ADDRESS.CITY             AS CITY,
    c.CUST_ADDRESS.STATE_PROVINCE   AS STATE_PROVINCE,
    c.CUST_ADDRESS.COUNTRY_ID       AS COUNTRY_ID,
    c.NLS_LANGUAGE,
    c.NLS_TERRITORY,
    c.ACCOUNT_MGR_ID,
    c.DATE_OF_BIRTH,
    c.MARITAL_STATUS,
    c.GENDER
FROM OE.CUSTOMERS c;

GRANT SELECT ON OE.V_CUSTOMERS_FLAT TO OE_RO;

-- =============================================================================
-- SECTION 5 : Vérification
-- =============================================================================
SELECT 'OE_RO créé avec succès' AS statut FROM DUAL;

SELECT GRANTEE, OWNER, TABLE_NAME, PRIVILEGE
FROM DBA_TAB_PRIVS
WHERE GRANTEE = 'OE_RO'
ORDER BY OWNER, TABLE_NAME;


COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 00
-- =============================================================================
