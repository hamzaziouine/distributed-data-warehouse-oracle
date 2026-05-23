-- ============================================================
-- SCRIPT 08 - INDICATEURS RH OPÉRATIONNELS (KPI VIEWS)
-- ============================================================
-- 6 vues KPI dans PDB1 (HR_CENTRAL) :
-- 1. KPI_EFFECTIF_REGION      2. KPI_EFFECTIF_DEPARTEMENT
-- 3. KPI_REPARTITION_GEO      4. KPI_ANCIENNETE_REGION
-- 5. KPI_MANAGERS_REGION      6. KPI_POSTES_REGION
-- Exécution : HR_CENTRAL sur PDB1 (ou SYSDBA)
-- Prérequis : Scripts 00-07 exécutés
-- ============================================================

CONNECT HR_CENTRAL/Welcome1@pdb1


-- ============================================================
-- KPI 1 : Effectif par région
-- ============================================================

CREATE OR REPLACE VIEW HR_CENTRAL.KPI_EFFECTIF_REGION AS
SELECT
    r.REGION_NAME                                           AS region,
    COUNT(eg.EMPLOYEE_ID)                                   AS effectif_total,
    ROUND(COUNT(eg.EMPLOYEE_ID) * 100.0 /
          SUM(COUNT(eg.EMPLOYEE_ID)) OVER (), 1)            AS pct_global
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME;

SELECT * FROM HR_CENTRAL.KPI_EFFECTIF_REGION;


-- ============================================================
-- KPI 2 : Effectif par département (avec région)
-- ============================================================

CREATE OR REPLACE VIEW HR_CENTRAL.KPI_EFFECTIF_DEPARTEMENT AS
SELECT
    r.REGION_NAME                   AS region,
    d.DEPARTMENT_NAME               AS departement,
    COUNT(eg.EMPLOYEE_ID)           AS effectif,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 1) AS anciennete_moy_ans
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME, d.DEPARTMENT_NAME;

SELECT * FROM HR_CENTRAL.KPI_EFFECTIF_DEPARTEMENT;


-- ============================================================
-- KPI 3 : Répartition géographique par pays
-- ============================================================

CREATE OR REPLACE VIEW HR_CENTRAL.KPI_REPARTITION_GEO AS
SELECT
    r.REGION_NAME                   AS region,
    co.COUNTRY_NAME                 AS pays,
    l.CITY                          AS ville,
    COUNT(eg.EMPLOYEE_ID)           AS effectif
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME, co.COUNTRY_NAME, l.CITY;

SELECT * FROM HR_CENTRAL.KPI_REPARTITION_GEO;


-- ============================================================
-- KPI 4 : Ancienneté par région
-- ============================================================

CREATE OR REPLACE VIEW HR_CENTRAL.KPI_ANCIENNETE_REGION AS
SELECT
    r.REGION_NAME                                                           AS region,
    COUNT(eg.EMPLOYEE_ID)                                                   AS effectif,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 2)              AS anciennete_moy_ans,
    ROUND(MIN(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 2)              AS anciennete_min_ans,
    ROUND(MAX(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 2)              AS anciennete_max_ans,
    MIN(eg.HIRE_DATE)                                                        AS premiere_embauche,
    MAX(eg.HIRE_DATE)                                                        AS derniere_embauche
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME;

SELECT * FROM HR_CENTRAL.KPI_ANCIENNETE_REGION;


-- ============================================================
-- KPI 5 : Managers par région
-- ============================================================
-- Un employé est manager s'il apparaît dans MANAGER_ID d'un autre employé

CREATE OR REPLACE VIEW HR_CENTRAL.KPI_MANAGERS_REGION AS
SELECT
    r.REGION_NAME                   AS region,
    COUNT(DISTINCT eg.EMPLOYEE_ID)  AS nb_managers,
    ROUND(COUNT(DISTINCT eg.EMPLOYEE_ID) * 100.0 /
          (SELECT COUNT(*) FROM HR_CENTRAL.EMPLOYEES_GLOBAL WHERE region_code = eg.region_code),
          1)                         AS pct_managers_dans_region
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
WHERE eg.EMPLOYEE_ID IN (
    SELECT DISTINCT MANAGER_ID
    FROM HR_CENTRAL.EMPLOYEES_GLOBAL
    WHERE MANAGER_ID IS NOT NULL
)
GROUP BY r.REGION_NAME, eg.region_code;

SELECT * FROM HR_CENTRAL.KPI_MANAGERS_REGION;


-- ============================================================
-- KPI 6 : Postes par région
-- ============================================================

CREATE OR REPLACE VIEW HR_CENTRAL.KPI_POSTES_REGION AS
SELECT
    r.REGION_NAME                   AS region,
    j.JOB_ID,
    j.JOB_TITLE,
    COUNT(eg.EMPLOYEE_ID)           AS nb_employes_poste
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.JOBS                         j  ON eg.JOB_ID        = j.JOB_ID
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME, j.JOB_ID, j.JOB_TITLE;

SELECT * FROM HR_CENTRAL.KPI_POSTES_REGION;

SELECT 'Tous les KPI RH créés avec succès dans PDB1 (HR_CENTRAL)' AS statut FROM DUAL;

COMMIT;
