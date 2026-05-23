-- ============================================================
-- SCRIPT 04 - FRAGMENTATION HYBRIDE : PDB2 (EMEA) et PDB3 (APAC)
-- ============================================================
-- Horizontale : seuls les employés de la région concernée
-- Verticale   : SALARY et COMMISSION_PCT EXCLUES
-- Exécution : SYSDBA depuis le CDB root
-- Prérequis : Scripts 00-02 exécutés
-- ============================================================


-- ============================================================
-- PDB2 — Fragment EMEA (region_id IN (10, 50))
-- ============================================================
CONNECT HR_EMEA/Welcome1@pdb2

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE HR_EMEA.EMPLOYEES_EMEA';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE HR_EMEA.EMPLOYEES_EMEA AS
SELECT
    e.EMPLOYEE_ID,
    e.FIRST_NAME,
    e.LAST_NAME,
    e.EMAIL,
    e.PHONE_NUMBER,
    e.HIRE_DATE,
    e.JOB_ID,
    -- e.SALARY         -- EXCLU : donnée sensible
    -- e.COMMISSION_PCT -- EXCLU : donnée sensible
    e.MANAGER_ID,
    e.DEPARTMENT_ID
FROM HR.EMPLOYEES@LNK_PDB1_HR      e
LEFT JOIN HR.DEPARTMENTS@LNK_PDB1_HR    d  ON e.DEPARTMENT_ID = d.DEPARTMENT_ID
LEFT JOIN HR.LOCATIONS@LNK_PDB1_HR      l  ON d.LOCATION_ID   = l.LOCATION_ID
LEFT JOIN HR.COUNTRIES@LNK_PDB1_HR      co ON l.COUNTRY_ID    = co.COUNTRY_ID
WHERE co.REGION_ID IN (10, 50);
-- Colonnes géographiques disponibles via tables de référence (script 05) et vue (script 06)

CREATE INDEX HR_EMEA.IDX_EE_EMPID ON HR_EMEA.EMPLOYEES_EMEA(EMPLOYEE_ID);
CREATE INDEX HR_EMEA.IDX_EE_DEPT  ON HR_EMEA.EMPLOYEES_EMEA(DEPARTMENT_ID);

ALTER TABLE HR_EMEA.EMPLOYEES_EMEA ADD CONSTRAINT PK_EMPLOYEES_EMEA PRIMARY KEY (EMPLOYEE_ID);

-- DBA_TAB_COLUMNS car le script s'exécute en SYSDBA (USER = SYS)
SELECT COLUMN_NAME, DATA_TYPE
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_EMEA'
  AND TABLE_NAME = 'EMPLOYEES_EMEA'
ORDER BY COLUMN_ID;

SELECT 'EMPLOYEES_EMEA (EMEA) : ' || COUNT(*) || ' employés' AS statut
FROM HR_EMEA.EMPLOYEES_EMEA;


-- ============================================================
-- PDB3 — Fragment APAC (region_id = 30)
-- ============================================================
CONNECT HR_APAC/Welcome1@pdb3

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE HR_APAC.EMPLOYEES_APAC';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE HR_APAC.EMPLOYEES_APAC AS
SELECT
    e.EMPLOYEE_ID,
    e.FIRST_NAME,
    e.LAST_NAME,
    e.EMAIL,
    e.PHONE_NUMBER,
    e.HIRE_DATE,
    e.JOB_ID,
    -- e.SALARY         -- EXCLU : donnée sensible
    -- e.COMMISSION_PCT -- EXCLU : donnée sensible
    e.MANAGER_ID,
    e.DEPARTMENT_ID
FROM HR.EMPLOYEES@LNK_PDB1_HR      e
LEFT JOIN HR.DEPARTMENTS@LNK_PDB1_HR    d  ON e.DEPARTMENT_ID = d.DEPARTMENT_ID
LEFT JOIN HR.LOCATIONS@LNK_PDB1_HR      l  ON d.LOCATION_ID   = l.LOCATION_ID
LEFT JOIN HR.COUNTRIES@LNK_PDB1_HR      co ON l.COUNTRY_ID    = co.COUNTRY_ID
WHERE co.REGION_ID = 30;

CREATE INDEX HR_APAC.IDX_EAPAC_EMPID ON HR_APAC.EMPLOYEES_APAC(EMPLOYEE_ID);
CREATE INDEX HR_APAC.IDX_EA_DEPT     ON HR_APAC.EMPLOYEES_APAC(DEPARTMENT_ID);

ALTER TABLE HR_APAC.EMPLOYEES_APAC ADD CONSTRAINT PK_EMPLOYEES_APAC PRIMARY KEY (EMPLOYEE_ID);

SELECT COLUMN_NAME, DATA_TYPE
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_APAC'
  AND TABLE_NAME = 'EMPLOYEES_APAC'
ORDER BY COLUMN_ID;

SELECT 'EMPLOYEES_APAC (APAC) : ' || COUNT(*) || ' employés' AS statut
FROM HR_APAC.EMPLOYEES_APAC;


-- ============================================================
-- Vérification croisée — total des fragments vs source
-- ============================================================
CONNECT HR_CENTRAL/Welcome1@pdb1

SELECT
    'Source HR.EMPLOYEES (PDB1)'   AS fragment,
    COUNT(*)                        AS effectif
FROM HR.EMPLOYEES
UNION ALL
SELECT
    'HR_AMER.EMPLOYEES_AMER (PDB1)',
    COUNT(*)
FROM HR_AMER.EMPLOYEES_AMER
UNION ALL
SELECT
    'HR_EMEA.EMPLOYEES_EMEA (PDB2)',
    COUNT(*)
FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2
UNION ALL
SELECT
    'HR_APAC.EMPLOYEES_APAC (PDB3)',
    COUNT(*)
FROM HR_APAC.EMPLOYEES_APAC@LNK_PDB3;

COMMIT;
