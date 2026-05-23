-- ============================================================
-- SCRIPT 03 - FRAGMENTATION HORIZONTALE : PDB1
-- ============================================================
-- EMPLOYEES_FULL (HR_CENTRAL) : tous les employés, toutes colonnes
-- EMPLOYEES_AMER (HR_AMER)    : fragment Amériques (region_id=20)
-- PDB1 est la seule PDB à détenir SALARY et COMMISSION_PCT.
-- Exécution : SYSDBA sur PDB1
-- Prérequis : Scripts 00-01 exécutés, schéma HR installé
-- ============================================================

ALTER SESSION SET CONTAINER = PDB1;


-- ============================================================
-- Table complète — tous les employés + enrichissement géographique
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE HR_CENTRAL.EMPLOYEES_FULL';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE HR_CENTRAL.EMPLOYEES_FULL AS
SELECT
    e.EMPLOYEE_ID,
    e.FIRST_NAME,
    e.LAST_NAME,
    e.EMAIL,
    e.PHONE_NUMBER,
    e.HIRE_DATE,
    e.JOB_ID,
    e.SALARY,
    e.COMMISSION_PCT,
    e.MANAGER_ID,
    e.DEPARTMENT_ID,
    d.DEPARTMENT_NAME,
    l.CITY,
    l.STATE_PROVINCE,
    co.COUNTRY_ID,
    co.COUNTRY_NAME,
    r.REGION_ID,
    r.REGION_NAME
FROM HR.EMPLOYEES      e
LEFT JOIN HR.DEPARTMENTS    d  ON e.DEPARTMENT_ID  = d.DEPARTMENT_ID
LEFT JOIN HR.LOCATIONS      l  ON d.LOCATION_ID    = l.LOCATION_ID
LEFT JOIN HR.COUNTRIES      co ON l.COUNTRY_ID     = co.COUNTRY_ID
LEFT JOIN HR.REGIONS        r  ON co.REGION_ID     = r.REGION_ID;
-- LEFT JOIN pour inclure l'employé 178 (Kimberely Grant, DEPARTMENT_ID NULL)

CREATE INDEX HR_CENTRAL.IDX_EF_EMPID    ON HR_CENTRAL.EMPLOYEES_FULL(EMPLOYEE_ID);
CREATE INDEX HR_CENTRAL.IDX_EF_REGION   ON HR_CENTRAL.EMPLOYEES_FULL(REGION_ID);
CREATE INDEX HR_CENTRAL.IDX_EF_DEPT     ON HR_CENTRAL.EMPLOYEES_FULL(DEPARTMENT_ID);

SELECT REGION_NAME, COUNT(*) AS effectif
FROM HR_CENTRAL.EMPLOYEES_FULL
GROUP BY REGION_NAME
ORDER BY REGION_NAME;

SELECT 'EMPLOYEES_FULL créé (' || COUNT(*) || ' lignes)' AS statut
FROM HR_CENTRAL.EMPLOYEES_FULL;


-- ============================================================
-- Fragment Amériques (HR_AMER) — données complètes
-- ============================================================
-- Horizontale : region_id=20 uniquement
-- Verticale : toutes les colonnes (base centrale autorisée)

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE HR_AMER.EMPLOYEES_AMER';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

CREATE TABLE HR_AMER.EMPLOYEES_AMER AS
SELECT
    e.EMPLOYEE_ID,
    e.FIRST_NAME,
    e.LAST_NAME,
    e.EMAIL,
    e.PHONE_NUMBER,
    e.HIRE_DATE,
    e.JOB_ID,
    e.SALARY,
    e.COMMISSION_PCT,
    e.MANAGER_ID,
    e.DEPARTMENT_ID,
    d.DEPARTMENT_NAME,
    l.CITY,
    co.COUNTRY_NAME,
    r.REGION_NAME
FROM HR.EMPLOYEES      e
LEFT JOIN HR.DEPARTMENTS    d  ON e.DEPARTMENT_ID  = d.DEPARTMENT_ID
LEFT JOIN HR.LOCATIONS      l  ON d.LOCATION_ID    = l.LOCATION_ID
LEFT JOIN HR.COUNTRIES      co ON l.COUNTRY_ID     = co.COUNTRY_ID
LEFT JOIN HR.REGIONS        r  ON co.REGION_ID     = r.REGION_ID
WHERE r.REGION_ID = 20
   OR (e.DEPARTMENT_ID IS NULL);
-- Employés sans département rattachés au fragment AMER (base centrale)

CREATE INDEX HR_AMER.IDX_EA_EMPID  ON HR_AMER.EMPLOYEES_AMER(EMPLOYEE_ID);
CREATE INDEX HR_AMER.IDX_EA_DEPT   ON HR_AMER.EMPLOYEES_AMER(DEPARTMENT_ID);

ALTER TABLE HR_AMER.EMPLOYEES_AMER ADD CONSTRAINT PK_EMPLOYEES_AMER PRIMARY KEY (EMPLOYEE_ID);

GRANT SELECT ON HR_AMER.EMPLOYEES_AMER TO HR_CENTRAL;

SELECT 'EMPLOYEES_AMER (région US) : ' || COUNT(*) || ' employés' AS statut
FROM HR_AMER.EMPLOYEES_AMER;


-- ============================================================
-- Vérification de la cohérence
-- ============================================================

SELECT
    'EMPLOYEES_FULL'  AS table_name,
    COUNT(*)          AS nb_lignes,
    'Toutes régions'  AS perimetre
FROM HR_CENTRAL.EMPLOYEES_FULL
UNION ALL
SELECT
    'EMPLOYEES_AMER',
    COUNT(*),
    'Amériques (region_id=20)'
FROM HR_AMER.EMPLOYEES_AMER;

SELECT COLUMN_NAME, DATA_TYPE, NULLABLE
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_AMER'
  AND TABLE_NAME = 'EMPLOYEES_AMER'
  AND COLUMN_NAME IN ('SALARY', 'COMMISSION_PCT');

COMMIT;
