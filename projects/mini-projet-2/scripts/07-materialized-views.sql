-- ============================================================
-- SCRIPT 07 - VUES MATÉRIALISÉES ET DBMS_SCHEDULER
-- ============================================================
-- 4 MVs de synthèse RH dans PDB1 (HR_CENTRAL)
-- Job de rafraîchissement automatique toutes les 5 minutes
-- Exécution : SYSDBA sur PDB1
-- Prérequis : Scripts 00-06 exécutés
-- ============================================================

CONNECT HR_CENTRAL/Welcome1@pdb1


-- ============================================================
-- MV — Effectif par région
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW HR_CENTRAL.MV_HEADCOUNT_REGION';
EXCEPTION
    WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF;
END;
/

CREATE MATERIALIZED VIEW HR_CENTRAL.MV_HEADCOUNT_REGION
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    r.REGION_NAME,
    COUNT(eg.EMPLOYEE_ID)                               AS effectif,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 1) AS anciennete_moy_ans
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME;

SELECT 'MV_HEADCOUNT_REGION créée' AS statut FROM DUAL;
SELECT * FROM HR_CENTRAL.MV_HEADCOUNT_REGION ORDER BY REGION_NAME;


-- ============================================================
-- MV — Effectif par département
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW HR_CENTRAL.MV_HEADCOUNT_DEPT';
EXCEPTION
    WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF;
END;
/

CREATE MATERIALIZED VIEW HR_CENTRAL.MV_HEADCOUNT_DEPT
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    d.DEPARTMENT_NAME,
    r.REGION_NAME,
    COUNT(eg.EMPLOYEE_ID) AS effectif
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY d.DEPARTMENT_NAME, r.REGION_NAME;

SELECT 'MV_HEADCOUNT_DEPT créée' AS statut FROM DUAL;


-- ============================================================
-- MV — Ancienneté par région
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW HR_CENTRAL.MV_ANCIENNETE_REGION';
EXCEPTION
    WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF;
END;
/

CREATE MATERIALIZED VIEW HR_CENTRAL.MV_ANCIENNETE_REGION
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    r.REGION_NAME,
    ROUND(AVG(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 2)  AS anciennete_moy_ans,
    ROUND(MIN(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 2)  AS anciennete_min_ans,
    ROUND(MAX(MONTHS_BETWEEN(SYSDATE, eg.HIRE_DATE) / 12), 2)  AS anciennete_max_ans,
    MIN(eg.HIRE_DATE)                                            AS plus_ancienne_embauche,
    MAX(eg.HIRE_DATE)                                            AS embauche_recente
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME;

SELECT 'MV_ANCIENNETE_REGION créée' AS statut FROM DUAL;


-- ============================================================
-- MV — Répartition géographique par pays
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW HR_CENTRAL.MV_REPARTITION_PAYS';
EXCEPTION
    WHEN OTHERS THEN IF SQLCODE != -12003 THEN RAISE; END IF;
END;
/

CREATE MATERIALIZED VIEW HR_CENTRAL.MV_REPARTITION_PAYS
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    r.REGION_NAME,
    co.COUNTRY_NAME,
    l.CITY,
    COUNT(eg.EMPLOYEE_ID) AS effectif
FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
GROUP BY r.REGION_NAME, co.COUNTRY_NAME, l.CITY;

SELECT 'MV_REPARTITION_PAYS créée' AS statut FROM DUAL;


-- ============================================================
-- DBMS_SCHEDULER — Rafraîchissement automatique (5 min)
-- ============================================================
-- En production, créer ce job connecté en HR_CENTRAL (pas SYSDBA)
BEGIN
    BEGIN
        DBMS_SCHEDULER.DROP_JOB('HR_CENTRAL.JOB_REFRESH_HR_MVS');
    EXCEPTION
        WHEN OTHERS THEN NULL;
    END;

    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'HR_CENTRAL.JOB_REFRESH_HR_MVS',
        job_type        => 'PLSQL_BLOCK',
        job_action      => '
BEGIN
    DBMS_MVIEW.REFRESH(''HR_CENTRAL.MV_HEADCOUNT_REGION'',  ''C'');
    DBMS_MVIEW.REFRESH(''HR_CENTRAL.MV_HEADCOUNT_DEPT'',    ''C'');
    DBMS_MVIEW.REFRESH(''HR_CENTRAL.MV_ANCIENNETE_REGION'', ''C'');
    DBMS_MVIEW.REFRESH(''HR_CENTRAL.MV_REPARTITION_PAYS'',  ''C'');
END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY; INTERVAL=5',
        end_date        => NULL,
        enabled         => TRUE,
        comments        => 'Rafraîchissement toutes les 5 minutes des MVs RH opérationnelles'
    );
END;
/

SELECT JOB_NAME, STATE, LAST_START_DATE, NEXT_RUN_DATE, REPEAT_INTERVAL
FROM USER_SCHEDULER_JOBS
WHERE JOB_NAME = 'JOB_REFRESH_HR_MVS'
;

SELECT 'Job JOB_REFRESH_HR_MVS créé et activé (intervalle : 5 min)' AS statut FROM DUAL;

COMMIT;
