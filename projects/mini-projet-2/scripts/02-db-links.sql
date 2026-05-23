-- ============================================================
-- SCRIPT 02 - DATABASE LINKS INTER-PDB
-- ============================================================
-- Phase chargement : PDB2/PDB3 --> PDB1 (HR_RO)
-- Phase consolidation : PDB1 (HR_CENTRAL) --> PDB2/PDB3
-- Chaque DB Link est créé sous son propriétaire (pas SYS)
-- Exécution : SYSDBA depuis le CDB root
-- Prérequis : Scripts 00-01 exécutés, tnsnames.ora configuré
-- ============================================================


-- ============================================================
-- PDB2 — DB Link HR_EMEA --> PDB1 (HR_RO)
-- ============================================================
-- Créé sous HR_EMEA pour lui appartenir (pas sous SYS/SYSDBA)
CONNECT HR_EMEA/Welcome1@pdb2

BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB1_HR';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB1_HR
    CONNECT TO HR_RO IDENTIFIED BY Welcome1
    USING 'pdb1';

SELECT COUNT(*) AS nb_regions FROM HR.REGIONS@LNK_PDB1_HR;

SELECT 'DB Link LNK_PDB1_HR créé dans PDB2 (HR_EMEA)' AS statut FROM DUAL;


-- ============================================================
-- PDB3 — DB Link HR_APAC --> PDB1 (HR_RO)
-- ============================================================
CONNECT HR_APAC/Welcome1@pdb3

BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB1_HR';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB1_HR
    CONNECT TO HR_RO IDENTIFIED BY Welcome1
    USING 'pdb1';

SELECT COUNT(*) AS nb_regions FROM HR.REGIONS@LNK_PDB1_HR;

SELECT 'DB Link LNK_PDB1_HR créé dans PDB3 (HR_APAC)' AS statut FROM DUAL;


-- ============================================================
-- PDB1 — DB Links HR_CENTRAL --> PDB2 et PDB3
-- ============================================================
CONNECT HR_CENTRAL/Welcome1@pdb1

-- Lien vers PDB2 (EMEA)
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB2';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB2
    CONNECT TO HR_EMEA IDENTIFIED BY Welcome1
    USING 'pdb2';

-- EMPLOYEES_EMEA n'existe pas encore (script 04) — test via DUAL
SELECT 1 AS connexion_ok FROM DUAL@LNK_PDB2;

SELECT 'DB Link LNK_PDB2 créé dans PDB1 (HR_CENTRAL)' AS statut FROM DUAL;

-- Lien vers PDB3 (APAC)
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB3';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB3
    CONNECT TO HR_APAC IDENTIFIED BY Welcome1
    USING 'pdb3';

SELECT 1 AS connexion_ok FROM DUAL@LNK_PDB3;

SELECT 'DB Link LNK_PDB3 créé dans PDB1 (HR_CENTRAL)' AS statut FROM DUAL;


-- ============================================================
-- Vérification globale des DB Links
-- ============================================================
CONNECT / AS SYSDBA

ALTER SESSION SET CONTAINER = PDB1;
SELECT 'PDB1' AS pdb, DB_LINK, USERNAME, HOST, CREATED
FROM DBA_DB_LINKS
ORDER BY DB_LINK;

ALTER SESSION SET CONTAINER = PDB2;
SELECT 'PDB2' AS pdb, DB_LINK, USERNAME, HOST, CREATED
FROM DBA_DB_LINKS
ORDER BY DB_LINK;

ALTER SESSION SET CONTAINER = PDB3;
SELECT 'PDB3' AS pdb, DB_LINK, USERNAME, HOST, CREATED
FROM DBA_DB_LINKS
ORDER BY DB_LINK;

COMMIT;
