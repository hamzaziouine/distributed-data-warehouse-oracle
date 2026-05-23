-- =============================================================================
-- SCRIPT 02 - CRÉATION DES DATABASE LINKS
-- =============================================================================
-- Description : Ce script crée les liens inter-PDB nécessaires à la
--               fragmentation et à la consolidation des données.
--
--   PDB2 (OE_EU)      --> LNK_PDB1  --> PDB1 (OE_RO) : lecture des données sources
--   PDB3 (OE_AS)      --> LNK_PDB1  --> PDB1 (OE_RO) : lecture des données sources
--   PDB1 (DW_CENTRAL) --> LNK_PDB2  --> PDB2 (OE_EU) : consolidation EU
--   PDB1 (DW_CENTRAL) --> LNK_PDB3  --> PDB3 (OE_AS) : consolidation AS
--
-- IMPORTANT : Ce script DOIT être exécuté via SQL*Plus.
--             Un CREATE DATABASE LINK appartient à l'utilisateur connecté au
--             moment de sa création. Utiliser ALTER SESSION SET CONTAINER en
--             tant que SYSDBA crée les liens appartenant à SYS, ce qui empêche
--             OE_EU, OE_AS et DW_CENTRAL de les utiliser.
--             Les sections ci-dessous utilisent des commandes CONNECT SQL*Plus
--             pour garantir le bon propriétaire de chaque lien.
--
-- Prérequis   : Script 00 et 01 exécutés, tnsnames.ora configuré avec
--               les entrées pdb1, pdb2, pdb3 pointant vers les bons services Oracle
-- =============================================================================

-- =============================================================================
-- SECTION 1 : PDB2 — DB Link LNK_PDB1 appartenant à OE_EU
-- =============================================================================
CONNECT OE_EU/Welcome1@pdb2
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB1';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB1
    CONNECT TO OE_RO IDENTIFIED BY Welcome1
    USING 'pdb1';


SELECT COUNT(*) AS nb_regions_via_lien
FROM HR.REGIONS@LNK_PDB1;

SELECT 'DB Link LNK_PDB1 créé dans PDB2 (propriétaire : OE_EU)' AS statut FROM DUAL;

-- =============================================================================
-- SECTION 2 : PDB3 — DB Link LNK_PDB1 appartenant à OE_AS
-- =============================================================================
CONNECT OE_AS/Welcome1@pdb3

BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB1';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB1
    CONNECT TO OE_RO IDENTIFIED BY Welcome1
    USING 'pdb1';


SELECT COUNT(*) AS nb_regions_via_lien
FROM HR.REGIONS@LNK_PDB1;

SELECT 'DB Link LNK_PDB1 créé dans PDB3 (propriétaire : OE_AS)' AS statut FROM DUAL;

-- =============================================================================
-- SECTION 3 : PDB1 — DB Links LNK_PDB2 et LNK_PDB3 appartenant à DW_CENTRAL
-- =============================================================================
CONNECT DW_CENTRAL/Welcome1@pdb1
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB2';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB2
    CONNECT TO OE_EU IDENTIFIED BY Welcome1
    USING 'pdb2';

-- Verification deferred to script 03 (target tables don't exist yet at this point)
SELECT 'DB Link LNK_PDB2 créé dans PDB1 (propriétaire : DW_CENTRAL)' AS statut FROM DUAL;

BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK LNK_PDB3';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2024 THEN RAISE; END IF;
END;
/

CREATE DATABASE LINK LNK_PDB3
    CONNECT TO OE_AS IDENTIFIED BY Welcome1
    USING 'pdb3';

-- Verification deferred to script 03 (target tables don't exist yet at this point)
SELECT 'DB Link LNK_PDB3 créé dans PDB1 (propriétaire : DW_CENTRAL)' AS statut FROM DUAL;

-- =============================================================================
-- SECTION 4 : Vérification globale des DB Links
-- =============================================================================
CONNECT / as sysdba
ALTER SESSION SET CONTAINER = PDB1;

SELECT DB_LINK, USERNAME, HOST, OWNER, CREATED
FROM DBA_DB_LINKS
ORDER BY OWNER, DB_LINK;


COMMIT;
-- =============================================================================
-- FIN DU SCRIPT 02
-- =============================================================================
