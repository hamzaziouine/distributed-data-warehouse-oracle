-- =============================================================================
-- SCRIPT 02 : CREATION DES DATABASE LINKS (TOPOLOGIE COMPLETE)
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Création de la topologie complète des DB Links entre les 3
--                PDBs (maillage complet 3x2 = 6 liens bidirectionnels).
--                Chaque PDB peut accéder aux deux autres.
-- Topologie    :
--                PDB1 <---> PDB2
--                PDB1 <---> PDB3
--                PDB2 <---> PDB3
-- Ordre        : Exécuter après 01-users.sql
-- Prérequis    : Services listener 'pdb1','pdb2','pdb3' actifs
-- NOTE         : Les liens PUBLIC dans chaque PDB sont créés connecté en SYSDBA
--                sur ce PDB. Les liens PRIVES sont créés connectés en tant que
--                l'utilisateur propriétaire (OE_CT, HR_CENTRAL).
-- =============================================================================

-- =============================================================================
-- SECTION 1 : DB LINKS DEPUIS PDB1 VERS PDB2 ET PDB3
-- =============================================================================

-- CONNECT sys/Welcome1@pdb1 AS SYSDBA
CONNECT sys/Welcome1@pdb1 AS SYSDBA

-- Supprimer les liens PUBLIC existants si re-exécution
-- Les liens PUBLIC sont stockés avec owner = 'PUBLIC' dans dba_db_links
BEGIN
    FOR lnk IN (
        SELECT db_link FROM dba_db_links
        WHERE  db_link IN ('LINK_PDB2','LINK_PDB3')
        AND    owner = 'PUBLIC'
    ) LOOP
        EXECUTE IMMEDIATE 'DROP PUBLIC DATABASE LINK ' || lnk.db_link;
    END LOOP;
END;
/

-- Supprimer les liens PRIVES système si re-exécution
BEGIN
    FOR lnk IN (
        SELECT db_link FROM dba_db_links
        WHERE  db_link IN ('LINK_PDB2','LINK_PDB3')
        AND    owner != 'PUBLIC'
    ) LOOP
        EXECUTE IMMEDIATE 'DROP DATABASE LINK ' || lnk.db_link;
    END LOOP;
END;
/

-- Supprimer les liens dans le schéma DW_ADMIN
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK dw_admin.link_pdb2';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK dw_admin.link_pdb3';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- -------------------------------------------------------
-- Lien PUBLIC PDB1 → PDB2 (accès Europe)
-- -------------------------------------------------------
CREATE PUBLIC DATABASE LINK link_pdb2
    CONNECT TO system IDENTIFIED BY Welcome1
    USING 'pdb2';
-- -------------------------------------------------------
-- Lien PUBLIC PDB1 → PDB3 (accès Asie-Pacifique)
-- -------------------------------------------------------
CREATE PUBLIC DATABASE LINK link_pdb3
    CONNECT TO system IDENTIFIED BY Welcome1
    USING 'pdb3';

SELECT 'PDB1->PDB2' AS lien, COUNT(*) AS test
FROM   dual@link_pdb2
UNION ALL
SELECT 'PDB1->PDB3', COUNT(*)
FROM   dual@link_pdb3;
-- =============================================================================
-- SECTION 2 : DB LINKS DEPUIS PDB2 VERS PDB1 ET PDB3
-- =============================================================================

-- CONNECT sys/Welcome1@pdb2 AS SYSDBA
CONNECT sys/Welcome1@pdb2 AS SYSDBA

-- Supprimer les liens PUBLIC existants
BEGIN
    FOR lnk IN (
        SELECT db_link FROM dba_db_links
        WHERE  db_link IN ('LINK_PDB1','LINK_PDB3')
        AND    owner = 'PUBLIC'
    ) LOOP
        EXECUTE IMMEDIATE 'DROP PUBLIC DATABASE LINK ' || lnk.db_link;
    END LOOP;
END;
/
-- Supprimer les liens PRIVES existants
BEGIN
    FOR lnk IN (
        SELECT db_link FROM dba_db_links
        WHERE  db_link IN ('LINK_PDB1','LINK_PDB3')
        AND    owner != 'PUBLIC'
    ) LOOP
        EXECUTE IMMEDIATE 'DROP DATABASE LINK ' || lnk.db_link;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Lien PUBLIC PDB2 → PDB1 (accès Central + US)
-- -------------------------------------------------------
CREATE PUBLIC DATABASE LINK link_pdb1
    CONNECT TO system IDENTIFIED BY Welcome1
    USING 'pdb1';
-- -------------------------------------------------------
-- Lien PUBLIC PDB2 → PDB3 (accès Asie-Pacifique)
-- -------------------------------------------------------
CREATE PUBLIC DATABASE LINK link_pdb3
    CONNECT TO system IDENTIFIED BY Welcome1
    USING 'pdb3';

SELECT 'PDB2->PDB1' AS lien, COUNT(*) AS test
FROM   dual@link_pdb1
UNION ALL
SELECT 'PDB2->PDB3', COUNT(*)
FROM   dual@link_pdb3;
-- =============================================================================
-- SECTION 3 : DB LINKS DEPUIS PDB3 VERS PDB1 ET PDB2
-- =============================================================================

-- CONNECT sys/Welcome1@pdb3 AS SYSDBA
CONNECT sys/Welcome1@pdb3 AS SYSDBA

-- Supprimer les liens PUBLIC existants
BEGIN
    FOR lnk IN (
        SELECT db_link FROM dba_db_links
        WHERE  db_link IN ('LINK_PDB1','LINK_PDB2')
        AND    owner = 'PUBLIC'
    ) LOOP
        EXECUTE IMMEDIATE 'DROP PUBLIC DATABASE LINK ' || lnk.db_link;
    END LOOP;
END;
/
-- Supprimer les liens PRIVES existants
BEGIN
    FOR lnk IN (
        SELECT db_link FROM dba_db_links
        WHERE  db_link IN ('LINK_PDB1','LINK_PDB2')
        AND    owner != 'PUBLIC'
    ) LOOP
        EXECUTE IMMEDIATE 'DROP DATABASE LINK ' || lnk.db_link;
    END LOOP;
END;
/

-- -------------------------------------------------------
-- Lien PUBLIC PDB3 → PDB1 (accès Central + US)
-- -------------------------------------------------------
CREATE PUBLIC DATABASE LINK link_pdb1
    CONNECT TO system IDENTIFIED BY Welcome1
    USING 'pdb1';
-- -------------------------------------------------------
-- Lien PUBLIC PDB3 → PDB2 (accès Europe)
-- -------------------------------------------------------
CREATE PUBLIC DATABASE LINK link_pdb2
    CONNECT TO system IDENTIFIED BY Welcome1
    USING 'pdb2';

SELECT 'PDB3->PDB1' AS lien, COUNT(*) AS test
FROM   dual@link_pdb1
UNION ALL
SELECT 'PDB3->PDB2', COUNT(*)
FROM   dual@link_pdb2;
-- =============================================================================
-- SECTION 4 : DB LINKS PRIVES POUR OE_CT ET DW_ADMIN DANS PDB1
-- =============================================================================

CONNECT sys/Welcome1@pdb1 AS SYSDBA

-- DB Link privé pour OE_CT (utilisé dans les vues globales)
CONNECT oe_ct/Welcome1@pdb1
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK link_pdb2';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK link_pdb3';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE DATABASE LINK link_pdb2
    CONNECT TO oe_eu IDENTIFIED BY Welcome1
    USING 'pdb2';

CREATE DATABASE LINK link_pdb3
    CONNECT TO oe_as IDENTIFIED BY Welcome1
    USING 'pdb3';
-- DB Link privé pour HR_CENTRAL
CONNECT hr_central/Welcome1@pdb1
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK link_pdb2';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP DATABASE LINK link_pdb3';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE DATABASE LINK link_pdb2
    CONNECT TO hr_emea IDENTIFIED BY Welcome1
    USING 'pdb2';

CREATE DATABASE LINK link_pdb3
    CONNECT TO hr_apac IDENTIFIED BY Welcome1
    USING 'pdb3';
-- =============================================================================
-- SECTION 5 : VERIFICATION GLOBALE DE LA TOPOLOGIE
-- =============================================================================

CONNECT sys/Welcome1@FREE AS SYSDBA
CONNECT sys/Welcome1@pdb1 AS SYSDBA

SELECT 'PDB1' AS pdb, db_link, username, host
FROM   dba_db_links
ORDER  BY db_link;

CONNECT sys/Welcome1@pdb2 AS SYSDBA
SELECT 'PDB2' AS pdb, db_link, username, host
FROM   dba_db_links
ORDER  BY db_link;

CONNECT sys/Welcome1@pdb3 AS SYSDBA
SELECT 'PDB3' AS pdb, db_link, username, host
FROM   dba_db_links
ORDER  BY db_link;

SELECT 'DB LINKS CREES AVEC SUCCES - TOPOLOGIE COMPLETE' AS statut FROM dual;
