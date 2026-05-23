-- =============================================================================
-- SCRIPT 04 : FRAGMENTATION HYBRIDE DU SCHEMA HR
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Fragmentation HYBRIDE du schéma HR.
--
--                La fragmentation hybride combine :
--                  - Fragmentation HORIZONTALE (par région géographique)
--                  - Fragmentation VERTICALE (colonnes sensibles masquées
--                    dans les fragments régionaux : salary, commission_pct)
--
--                Architecture :
--                  PDB1 / HR_CENTRAL : employees_full  → TOUTES colonnes,
--                                      TOUTES régions (vision consolidée)
--                  PDB1 / HR_AMER    : employees_amer  → TOUTES colonnes,
--                                      region_id = 20 uniquement
--                  PDB2 / HR_EMEA    : employees_emea  → SANS salary/commission,
--                                      region_id IN (10, 50)
--                  PDB3 / HR_APAC    : employees_apac  → SANS salary/commission,
--                                      region_id = 30
--
--                Justification sécurité : les données salariales ne doivent
--                pas quitter le périmètre juridique américain/central.
--
-- Ordre        : Exécuter après 03-fragmentation-oe.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1 : HR_CENTRAL DANS PDB1 (Vision complète - toutes régions)
-- =============================================================================

CONNECT hr_central/Welcome1@pdb1

-- Nettoyage idempotent
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('EMPLOYEES_FULL','JOB_HISTORY_FULL')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE hr_central.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- EMPLOYEES_FULL : toutes les colonnes, tous les employés
-- Table maître pour la consolidation et les rapports DG
-- -------------------------------------------------------
CREATE TABLE hr_central.employees_full AS
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    e.salary,              -- Colonne sensible : présente uniquement dans HR_CENTRAL
    e.commission_pct,      -- Colonne sensible : présente uniquement dans HR_CENTRAL
    e.manager_id,
    e.department_id,
    -- Colonnes dénormalisées pour faciliter les rapports
    d.department_name,
    l.city,
    l.country_id,
    co.country_name,
    r.region_id,
    r.region_name
FROM   hr.employees   e
LEFT JOIN hr.departments d  ON d.department_id = e.department_id  -- LEFT JOIN: preserve employee #178 with NULL department_id in central view (will not appear in any regional fragment by design)
LEFT JOIN hr.locations   l  ON l.location_id   = d.location_id
LEFT JOIN hr.countries   co ON co.country_id   = l.country_id
LEFT JOIN hr.regions     r  ON r.region_id     = co.region_id;
-- Clé primaire
ALTER TABLE hr_central.employees_full
    ADD CONSTRAINT pk_emp_full PRIMARY KEY (employee_id);
-- Index pour les rapports fréquents
CREATE INDEX hr_central.idx_emp_full_dept   ON hr_central.employees_full (department_id);
CREATE INDEX hr_central.idx_emp_full_region ON hr_central.employees_full (region_id);
CREATE INDEX hr_central.idx_emp_full_hire   ON hr_central.employees_full (hire_date);
CREATE INDEX hr_central.idx_emp_full_job    ON hr_central.employees_full (job_id);
-- -------------------------------------------------------
-- JOB_HISTORY_FULL : historique complet des postes
-- -------------------------------------------------------
CREATE TABLE hr_central.job_history_full AS
SELECT
    jh.employee_id,
    jh.start_date,
    jh.end_date,
    jh.job_id,
    jh.department_id,
    j.job_title,
    d.department_name
FROM   hr.job_history jh
JOIN   hr.jobs        j  ON j.job_id       = jh.job_id
JOIN   hr.departments d  ON d.department_id = jh.department_id;

ALTER TABLE hr_central.job_history_full
    ADD CONSTRAINT pk_jh_full PRIMARY KEY (employee_id, start_date);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('HR_CENTRAL');
END;
/

-- =============================================================================
-- SECTION 2 : HR_AMER DANS PDB1 (Amérique - region_id = 20, données complètes)
-- =============================================================================

-- Nettoyage idempotent
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('EMPLOYEES_AMER','JOB_HISTORY_AMER')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE hr_amer.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- EMPLOYEES_AMER : employés américains AVEC salary/commission
-- Fragment horizontal de HR_CENTRAL pour region_id = 20
-- -------------------------------------------------------
CREATE TABLE hr_amer.employees_amer AS
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    e.salary,              -- Présent : juridiction américaine, autorisé
    e.commission_pct,      -- Présent : juridiction américaine, autorisé
    e.manager_id,
    e.department_id,
    d.department_name,
    l.city,
    l.country_id,
    co.country_name,
    r.region_id,
    r.region_name
FROM   hr.employees   e
JOIN   hr.departments d  ON d.department_id = e.department_id
JOIN   hr.locations   l  ON l.location_id   = d.location_id
JOIN   hr.countries   co ON co.country_id   = l.country_id
JOIN   hr.regions     r  ON r.region_id     = co.region_id
WHERE  r.region_id = 20;
-- Amérique uniquement

ALTER TABLE hr_amer.employees_amer
    ADD CONSTRAINT pk_emp_amer PRIMARY KEY (employee_id);
CREATE INDEX hr_amer.idx_emp_amer_dept ON hr_amer.employees_amer (department_id);
CREATE INDEX hr_amer.idx_emp_amer_hire ON hr_amer.employees_amer (hire_date);
-- -------------------------------------------------------
-- JOB_HISTORY_AMER
-- -------------------------------------------------------
CREATE TABLE hr_amer.job_history_amer AS
SELECT jh.*
FROM   hr.job_history jh
WHERE  jh.employee_id IN (SELECT employee_id FROM hr_amer.employees_amer);

ALTER TABLE hr_amer.job_history_amer
    ADD CONSTRAINT pk_jh_amer PRIMARY KEY (employee_id, start_date);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('HR_AMER');
END;
/

-- =============================================================================
-- SECTION 3 : HR_EMEA DANS PDB2 (Europe/Afrique - region_id IN (10, 50), RESTREINT)
-- =============================================================================

CONNECT hr_emea/Welcome1@pdb2

-- Nettoyage idempotent
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('EMPLOYEES_EMEA','JOB_HISTORY_EMEA')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE hr_emea.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- EMPLOYEES_EMEA : SANS salary NI commission_pct
-- Contrainte RGPD / confidentialité : les données salariales
-- ne transitent pas hors du système central
-- -------------------------------------------------------
CREATE TABLE hr_emea.employees_emea AS
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    -- salary       ABSENT intentionnellement (données confidentielles)
    -- commission_pct ABSENT intentionnellement
    e.manager_id,
    e.department_id,
    d.department_name,
    l.city,
    l.country_id,
    co.country_name,
    r.region_id,
    r.region_name
FROM   hr.employees@link_pdb1   e
JOIN   hr.departments@link_pdb1 d  ON d.department_id = e.department_id
JOIN   hr.locations@link_pdb1   l  ON l.location_id   = d.location_id
JOIN   hr.countries@link_pdb1   co ON co.country_id   = l.country_id
JOIN   hr.regions@link_pdb1     r  ON r.region_id     = co.region_id
WHERE  r.region_id IN (10, 50);
-- Europe et Moyen-Orient/Afrique

ALTER TABLE hr_emea.employees_emea
    ADD CONSTRAINT pk_emp_emea PRIMARY KEY (employee_id);
CREATE INDEX hr_emea.idx_emp_emea_dept   ON hr_emea.employees_emea (department_id);
CREATE INDEX hr_emea.idx_emp_emea_region ON hr_emea.employees_emea (region_id);
CREATE INDEX hr_emea.idx_emp_emea_hire   ON hr_emea.employees_emea (hire_date);
-- -------------------------------------------------------
-- JOB_HISTORY_EMEA (sans données salariales, elles ne sont pas dans job_history)
-- -------------------------------------------------------
CREATE TABLE hr_emea.job_history_emea AS
SELECT jh.*
FROM   hr.job_history@link_pdb1 jh
WHERE  jh.employee_id IN (SELECT employee_id FROM hr_emea.employees_emea);

ALTER TABLE hr_emea.job_history_emea
    ADD CONSTRAINT pk_jh_emea PRIMARY KEY (employee_id, start_date);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('HR_EMEA');
END;
/

-- =============================================================================
-- SECTION 4 : HR_APAC DANS PDB3 (Asie-Pacifique - region_id = 30, RESTREINT)
-- =============================================================================

CONNECT hr_apac/Welcome1@pdb3

-- Nettoyage idempotent
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name IN ('EMPLOYEES_APAC','JOB_HISTORY_APAC')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE hr_apac.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- -------------------------------------------------------
-- EMPLOYEES_APAC : SANS salary NI commission_pct
-- -------------------------------------------------------
CREATE TABLE hr_apac.employees_apac AS
SELECT
    e.employee_id,
    e.first_name,
    e.last_name,
    e.email,
    e.phone_number,
    e.hire_date,
    e.job_id,
    -- salary       ABSENT intentionnellement
    -- commission_pct ABSENT intentionnellement
    e.manager_id,
    e.department_id,
    d.department_name,
    l.city,
    l.country_id,
    co.country_name,
    r.region_id,
    r.region_name
FROM   hr.employees@link_pdb1   e
JOIN   hr.departments@link_pdb1 d  ON d.department_id = e.department_id
JOIN   hr.locations@link_pdb1   l  ON l.location_id   = d.location_id
JOIN   hr.countries@link_pdb1   co ON co.country_id   = l.country_id
JOIN   hr.regions@link_pdb1     r  ON r.region_id     = co.region_id
WHERE  r.region_id = 30;
-- Asie-Pacifique uniquement

ALTER TABLE hr_apac.employees_apac
    ADD CONSTRAINT pk_emp_apac PRIMARY KEY (employee_id);
CREATE INDEX hr_apac.idx_emp_apac_dept   ON hr_apac.employees_apac (department_id);
CREATE INDEX hr_apac.idx_emp_apac_region ON hr_apac.employees_apac (region_id);
CREATE INDEX hr_apac.idx_emp_apac_hire   ON hr_apac.employees_apac (hire_date);
-- -------------------------------------------------------
-- JOB_HISTORY_APAC
-- -------------------------------------------------------
CREATE TABLE hr_apac.job_history_apac AS
SELECT jh.*
FROM   hr.job_history@link_pdb1 jh
WHERE  jh.employee_id IN (SELECT employee_id FROM hr_apac.employees_apac);

ALTER TABLE hr_apac.job_history_apac
    ADD CONSTRAINT pk_jh_apac PRIMARY KEY (employee_id, start_date);

BEGIN
    DBMS_STATS.GATHER_SCHEMA_STATS('HR_APAC');
END;
/

-- =============================================================================
-- SECTION 5 : VERIFICATION DE LA FRAGMENTATION HYBRIDE HR
-- =============================================================================

CONNECT hr_central/Welcome1@pdb1

-- Vérification cohérence horizontale : somme fragments = total source
SELECT 'Source HR.EMPLOYEES (total)'    AS fragment, COUNT(*) AS nb
FROM   hr.employees
UNION ALL
SELECT 'HR_CENTRAL.EMPLOYEES_FULL',      COUNT(*) FROM hr_central.employees_full
UNION ALL
SELECT 'HR_AMER.EMPLOYEES_AMER (US)',     COUNT(*) FROM hr_amer.employees_amer
UNION ALL
SELECT 'HR_EMEA.EMPLOYEES_EMEA (EU via link)', COUNT(*)
FROM   hr_emea.employees_emea@link_pdb2
UNION ALL
SELECT 'HR_APAC.EMPLOYEES_APAC (AS via link)', COUNT(*)
FROM   hr_apac.employees_apac@link_pdb3;
-- Vérification sécurité : salary absent dans fragments régionaux
-- Ces requêtes doivent retourner ORA-00904 (colonne inexistante)
-- SELECT salary FROM hr_emea.employees_emea@link_pdb2;
-- doit échouer
-- SELECT salary FROM hr_apac.employees_apac@link_pdb3;
-- doit échouer

-- Vérification présence salary dans HR_CENTRAL et HR_AMER
SELECT 'HR_CENTRAL a salary'  AS verification,
       COUNT(CASE WHEN salary IS NOT NULL THEN 1 END) AS avec_salary,
       COUNT(CASE WHEN salary IS NULL     THEN 1 END) AS sans_salary
FROM   hr_central.employees_full
UNION ALL
SELECT 'HR_AMER a salary',
       COUNT(CASE WHEN salary IS NOT NULL THEN 1 END),
       COUNT(CASE WHEN salary IS NULL     THEN 1 END)
FROM   hr_amer.employees_amer;

SELECT 'FRAGMENTATION HR HYBRIDE TERMINEE' AS statut FROM dual;

-- =============================================================================
-- SECTION : GRANTS CROISES POUR CONSOLIDATION
-- =============================================================================
CONNECT hr_amer/Welcome1@pdb1
GRANT SELECT ON hr_amer.employees_amer   TO hr_central WITH GRANT OPTION;
GRANT SELECT ON hr_amer.job_history_amer TO hr_central WITH GRANT OPTION;

-- EMEA/APAC fragments accessed via DB Link with system credentials - no cross-PDB grant needed
