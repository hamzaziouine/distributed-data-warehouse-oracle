-- ============================================================
-- SCRIPT 00 - PRÉPARATION : Utilisateur HR_RO (lecture seule)
-- ============================================================
-- Crée HR_RO dans PDB1 : cible des DB Links depuis PDB2/PDB3.
-- Droits SELECT uniquement sur les 7 tables du schéma HR.
-- Exécution : SYSDBA sur PDB1
-- ============================================================

ALTER SESSION SET CONTAINER = PDB1;

-- Nettoyage préalable
BEGIN
    EXECUTE IMMEDIATE 'DROP USER HR_RO CASCADE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -1918 THEN RAISE; END IF;
        DBMS_OUTPUT.PUT_LINE('INFO : Utilisateur HR_RO inexistant, création en cours...');
END;
/

-- Création de l'utilisateur
CREATE USER HR_RO
    IDENTIFIED BY Welcome1
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 50M ON USERS;

GRANT CREATE SESSION TO HR_RO;

-- ============================================================
-- Droits de lecture sur le schéma HR
-- ============================================================

GRANT SELECT ON HR.EMPLOYEES      TO HR_RO;
GRANT SELECT ON HR.DEPARTMENTS    TO HR_RO;
GRANT SELECT ON HR.JOBS           TO HR_RO;
GRANT SELECT ON HR.JOB_HISTORY    TO HR_RO;
GRANT SELECT ON HR.LOCATIONS      TO HR_RO;
GRANT SELECT ON HR.COUNTRIES      TO HR_RO;
GRANT SELECT ON HR.REGIONS        TO HR_RO;

-- ============================================================
-- Vérification
-- ============================================================

SELECT 'HR_RO créé avec succès dans PDB1' AS statut FROM DUAL;

SELECT GRANTEE, OWNER, TABLE_NAME, PRIVILEGE
FROM DBA_TAB_PRIVS
WHERE GRANTEE = 'HR_RO'
ORDER BY OWNER, TABLE_NAME;

COMMIT;
