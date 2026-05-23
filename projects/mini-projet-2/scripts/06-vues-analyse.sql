-- ============================================================
-- SCRIPT 06 - VUES D'ANALYSE : CONSOLIDATION ET VUES RÉGIONALES
-- ============================================================
-- PDB1 : EMPLOYEES_GLOBAL (union 3 fragments, sans salary)
--         V_EMPLOYES_COMPLET (enrichie, salary inclus)
-- PDB2 : V_EMPLOYES_EMEA (vue locale enrichie)
-- PDB3 : V_EMPLOYES_APAC (vue locale enrichie)
-- Exécution : SYSDBA depuis le CDB root
-- Prérequis : Scripts 00-05 exécutés
-- ============================================================


-- ============================================================
-- PDB1 — Vue globale reconstituée (sans données sensibles)
-- ============================================================
CONNECT HR_CENTRAL/Welcome1@pdb1

CREATE OR REPLACE VIEW HR_CENTRAL.EMPLOYEES_GLOBAL AS
SELECT
    EMPLOYEE_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE_NUMBER,
    HIRE_DATE, JOB_ID, MANAGER_ID, DEPARTMENT_ID,
    'AMER' AS region_code
FROM HR_AMER.EMPLOYEES_AMER
UNION ALL
SELECT
    EMPLOYEE_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE_NUMBER,
    HIRE_DATE, JOB_ID, MANAGER_ID, DEPARTMENT_ID,
    'EMEA' AS region_code
FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2
UNION ALL
SELECT
    EMPLOYEE_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE_NUMBER,
    HIRE_DATE, JOB_ID, MANAGER_ID, DEPARTMENT_ID,
    'APAC' AS region_code
FROM HR_APAC.EMPLOYEES_APAC@LNK_PDB3;

SELECT region_code, COUNT(*) AS effectif
FROM HR_CENTRAL.EMPLOYEES_GLOBAL
GROUP BY region_code
ORDER BY region_code;

SELECT 'Vue EMPLOYEES_GLOBAL créée — ' || COUNT(*) || ' employés au total' AS statut
FROM HR_CENTRAL.EMPLOYEES_GLOBAL;


-- ============================================================
-- PDB1 — Vue complète enrichie (salary inclus, RH centraux)
-- ============================================================

CREATE OR REPLACE VIEW HR_CENTRAL.V_EMPLOYES_COMPLET AS
SELECT
    EMPLOYEE_ID,
    FIRST_NAME,
    LAST_NAME,
    EMAIL,
    PHONE_NUMBER,
    HIRE_DATE,
    JOB_ID,
    SALARY,
    COMMISSION_PCT,
    MANAGER_ID,
    DEPARTMENT_ID,
    DEPARTMENT_NAME,
    CITY,
    COUNTRY_NAME,
    REGION_NAME,
    TRUNC(MONTHS_BETWEEN(SYSDATE, HIRE_DATE) / 12, 1) AS anciennete_annees
FROM HR_CENTRAL.EMPLOYEES_FULL;

SELECT 'Vue V_EMPLOYES_COMPLET créée (données sensibles incluses, PDB1 uniquement)' AS statut FROM DUAL;


-- ============================================================
-- PDB2 — Vue régionale EMEA enrichie
-- ============================================================
CONNECT HR_EMEA/Welcome1@pdb2

CREATE OR REPLACE VIEW HR_EMEA.V_EMPLOYES_EMEA AS
SELECT
    e.EMPLOYEE_ID,
    e.FIRST_NAME,
    e.LAST_NAME,
    e.EMAIL,
    e.PHONE_NUMBER,
    e.HIRE_DATE,
    e.JOB_ID,
    j.JOB_TITLE,
    e.MANAGER_ID,
    e.DEPARTMENT_ID,
    d.DEPARTMENT_NAME,
    l.CITY,
    co.COUNTRY_NAME,
    r.REGION_NAME,
    TRUNC(MONTHS_BETWEEN(SYSDATE, e.HIRE_DATE) / 12, 1) AS anciennete_annees
FROM HR_EMEA.EMPLOYEES_EMEA   e
JOIN HR_EMEA.DEPARTMENTS       d  ON e.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR_EMEA.LOCATIONS         l  ON d.LOCATION_ID   = l.LOCATION_ID
JOIN HR_EMEA.COUNTRIES         co ON l.COUNTRY_ID    = co.COUNTRY_ID
JOIN HR_EMEA.REGIONS           r  ON co.REGION_ID    = r.REGION_ID
JOIN HR_EMEA.JOBS              j  ON e.JOB_ID        = j.JOB_ID;

SELECT REGION_NAME, COUNT(*) AS effectif
FROM HR_EMEA.V_EMPLOYES_EMEA
GROUP BY REGION_NAME;

SELECT 'Vue V_EMPLOYES_EMEA créée dans PDB2' AS statut FROM DUAL;


-- ============================================================
-- PDB3 — Vue régionale APAC enrichie
-- ============================================================
CONNECT HR_APAC/Welcome1@pdb3

CREATE OR REPLACE VIEW HR_APAC.V_EMPLOYES_APAC AS
SELECT
    e.EMPLOYEE_ID,
    e.FIRST_NAME,
    e.LAST_NAME,
    e.EMAIL,
    e.PHONE_NUMBER,
    e.HIRE_DATE,
    e.JOB_ID,
    j.JOB_TITLE,
    e.MANAGER_ID,
    e.DEPARTMENT_ID,
    d.DEPARTMENT_NAME,
    l.CITY,
    co.COUNTRY_NAME,
    r.REGION_NAME,
    TRUNC(MONTHS_BETWEEN(SYSDATE, e.HIRE_DATE) / 12, 1) AS anciennete_annees
FROM HR_APAC.EMPLOYEES_APAC    e
JOIN HR_APAC.DEPARTMENTS        d  ON e.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR_APAC.LOCATIONS          l  ON d.LOCATION_ID   = l.LOCATION_ID
JOIN HR_APAC.COUNTRIES          co ON l.COUNTRY_ID    = co.COUNTRY_ID
JOIN HR_APAC.REGIONS            r  ON co.REGION_ID    = r.REGION_ID
JOIN HR_APAC.JOBS               j  ON e.JOB_ID        = j.JOB_ID;

SELECT REGION_NAME, COUNT(*) AS effectif
FROM HR_APAC.V_EMPLOYES_APAC
GROUP BY REGION_NAME;

SELECT 'Vue V_EMPLOYES_APAC créée dans PDB3' AS statut FROM DUAL;

COMMIT;
