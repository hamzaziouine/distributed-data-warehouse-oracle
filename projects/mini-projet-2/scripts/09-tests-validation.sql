-- ============================================================
-- SCRIPT 09 - TESTS DE VALIDATION ET CONTRÔLE DE COHÉRENCE
-- ============================================================
-- 7 tests : effectifs, sécurité, affectation, MVs, doublons, DB Links
-- Exécution : SYSDBA depuis le CDB root
-- Prérequis : Scripts 00-08 exécutés
-- ============================================================


-- ============================================================
-- TEST 1 : Cohérence des effectifs (source vs fragments)
-- ============================================================
CONNECT HR_CENTRAL/Welcome1@pdb1

PROMPT ============================================================
PROMPT TEST 1 : Cohérence des effectifs (source vs fragments)
PROMPT ============================================================

SELECT
    'SOURCE HR.EMPLOYEES (PDB1)'    AS fragment,
    COUNT(*)                         AS effectif
FROM HR.EMPLOYEES
UNION ALL
SELECT 'AMER (HR_AMER.EMPLOYEES_AMER)',     COUNT(*) FROM HR_AMER.EMPLOYEES_AMER
UNION ALL
SELECT 'EMEA via LNK_PDB2',                COUNT(*) FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2
UNION ALL
SELECT 'APAC via LNK_PDB3',                COUNT(*) FROM HR_APAC.EMPLOYEES_APAC@LNK_PDB3
UNION ALL
SELECT 'GLOBAL (EMPLOYEES_GLOBAL)',         COUNT(*) FROM HR_CENTRAL.EMPLOYEES_GLOBAL;

SELECT
    src.total_source,
    (amer.cnt + emea.cnt + apac.cnt) AS total_fragments,
    CASE
        WHEN src.total_source = (amer.cnt + emea.cnt + apac.cnt)
        THEN 'OK - Fragments cohérents avec la source'
        ELSE 'ERREUR - Ecart detecte !'
    END AS resultat
FROM
    (SELECT COUNT(*) AS total_source FROM HR.EMPLOYEES) src,
    (SELECT COUNT(*) AS cnt FROM HR_AMER.EMPLOYEES_AMER) amer,
    (SELECT COUNT(*) AS cnt FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2) emea,
    (SELECT COUNT(*) AS cnt FROM HR_APAC.EMPLOYEES_APAC@LNK_PDB3) apac;


-- ============================================================
-- TEST 2 : Absence de SALARY/COMMISSION_PCT dans PDB2
-- ============================================================
PROMPT ============================================================
PROMPT TEST 2 : Absence de SALARY/COMMISSION_PCT dans PDB2 (HR_EMEA)
PROMPT ============================================================

CONNECT HR_EMEA/Welcome1@pdb2

-- DBA_TAB_COLUMNS car en SYSDBA, USER = SYS (USER_TAB_COLUMNS serait un faux positif)
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    'PRESENT - VIOLATION DE SECURITE !' AS alerte
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_EMEA'
  AND TABLE_NAME = 'EMPLOYEES_EMEA'
  AND COLUMN_NAME IN ('SALARY', 'COMMISSION_PCT');

SELECT
    CASE
        WHEN COUNT(*) = 0
        THEN 'OK - Aucune donnee sensible dans EMPLOYEES_EMEA (PDB2)'
        ELSE 'VIOLATION - Colonnes sensibles detectees dans PDB2 !'
    END AS resultat_securite
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_EMEA'
  AND TABLE_NAME = 'EMPLOYEES_EMEA'
  AND COLUMN_NAME IN ('SALARY', 'COMMISSION_PCT');

SELECT COLUMN_ID, COLUMN_NAME, DATA_TYPE, NULLABLE
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_EMEA'
  AND TABLE_NAME = 'EMPLOYEES_EMEA'
ORDER BY COLUMN_ID;


-- ============================================================
-- TEST 3 : Absence de SALARY/COMMISSION_PCT dans PDB3
-- ============================================================
PROMPT ============================================================
PROMPT TEST 3 : Absence de SALARY/COMMISSION_PCT dans PDB3 (HR_APAC)
PROMPT ============================================================

CONNECT HR_APAC/Welcome1@pdb3

SELECT
    CASE
        WHEN COUNT(*) = 0
        THEN 'OK - Aucune donnee sensible dans EMPLOYEES_APAC (PDB3)'
        ELSE 'VIOLATION - Colonnes sensibles detectees dans PDB3 !'
    END AS resultat_securite
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_APAC'
  AND TABLE_NAME = 'EMPLOYEES_APAC'
  AND COLUMN_NAME IN ('SALARY', 'COMMISSION_PCT');

SELECT COLUMN_ID, COLUMN_NAME, DATA_TYPE, NULLABLE
FROM ALL_TAB_COLUMNS
WHERE OWNER = 'HR_APAC'
  AND TABLE_NAME = 'EMPLOYEES_APAC'
ORDER BY COLUMN_ID;


-- ============================================================
-- TEST 4 : Affectation régionale correcte
-- ============================================================
PROMPT ============================================================
PROMPT TEST 4 : Controle de l affectation regionale
PROMPT ============================================================

CONNECT HR_CENTRAL/Welcome1@pdb1

SELECT
    CASE
        WHEN COUNT(*) = 0
        THEN 'OK - Fragment AMER contient uniquement region_id=20 (Ameriques)'
        ELSE 'ERREUR - Employes hors region Ameriques detectes dans AMER !'
    END AS resultat_affectation
FROM HR_AMER.EMPLOYEES_AMER ea
JOIN HR.DEPARTMENTS  d  ON ea.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
WHERE co.REGION_ID != 20;

SELECT
    CASE
        WHEN COUNT(*) = 0
        THEN 'OK - Fragment EMEA contient uniquement region_id IN (10, 50)'
        ELSE 'ERREUR - Employes hors region EMEA detectes !'
    END AS resultat_affectation
FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2 ee
JOIN HR.DEPARTMENTS  d  ON ee.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS    l  ON d.LOCATION_ID    = l.LOCATION_ID
JOIN HR.COUNTRIES   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
WHERE co.REGION_ID NOT IN (10, 50);

SELECT
    CASE
        WHEN COUNT(*) = 0
        THEN 'OK - Fragment APAC contient uniquement region_id=30 (Asie)'
        ELSE 'ERREUR - Employes hors region APAC detectes !'
    END AS resultat_affectation
FROM HR_APAC.EMPLOYEES_APAC@LNK_PDB3 eap
JOIN HR.DEPARTMENTS  d  ON eap.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS    l  ON d.LOCATION_ID     = l.LOCATION_ID
JOIN HR.COUNTRIES   co  ON l.COUNTRY_ID      = co.COUNTRY_ID
WHERE co.REGION_ID != 30;


-- ============================================================
-- TEST 5 : Cohérence MV vs calcul live
-- ============================================================
PROMPT ============================================================
PROMPT TEST 5 : Coherence MV vs calcul live
PROMPT ============================================================

CONNECT HR_CENTRAL/Welcome1@pdb1

SELECT
    mv.REGION_NAME,
    mv.EFFECTIF                                             AS effectif_mv,
    live.effectif_live,
    CASE
        WHEN mv.EFFECTIF = live.effectif_live
        THEN 'OK'
        ELSE 'ECART - MV obsolete, rafraichissement requis'
    END AS coherence
FROM HR_CENTRAL.MV_HEADCOUNT_REGION mv
JOIN (
    SELECT r.REGION_NAME, COUNT(eg.EMPLOYEE_ID) AS effectif_live
    FROM HR_CENTRAL.EMPLOYEES_GLOBAL    eg
    JOIN HR.DEPARTMENTS                  d  ON eg.DEPARTMENT_ID = d.DEPARTMENT_ID
    JOIN HR.LOCATIONS                    l  ON d.LOCATION_ID    = l.LOCATION_ID
    JOIN HR.COUNTRIES                   co  ON l.COUNTRY_ID     = co.COUNTRY_ID
    JOIN HR.REGIONS                      r  ON co.REGION_ID     = r.REGION_ID
    GROUP BY r.REGION_NAME
) live ON mv.REGION_NAME = live.REGION_NAME
ORDER BY mv.REGION_NAME;


-- ============================================================
-- TEST 6 : Absence de doublons inter-fragments
-- ============================================================
PROMPT ============================================================
PROMPT TEST 6 : Absence de doublons inter-fragments
PROMPT ============================================================

SELECT EMPLOYEE_ID, COUNT(*) AS nb_occurrences
FROM HR_CENTRAL.EMPLOYEES_GLOBAL
GROUP BY EMPLOYEE_ID
HAVING COUNT(*) > 1;

SELECT
    CASE
        WHEN COUNT(*) = 0
        THEN 'OK - Aucun doublon inter-fragments detecte'
        ELSE 'ERREUR - Doublons detectes dans EMPLOYEES_GLOBAL !'
    END AS resultat_doublons
FROM (
    SELECT EMPLOYEE_ID
    FROM HR_CENTRAL.EMPLOYEES_GLOBAL
    GROUP BY EMPLOYEE_ID
    HAVING COUNT(*) > 1
);


-- ============================================================
-- TEST 7 : État des DB Links
-- ============================================================
PROMPT ============================================================
PROMPT TEST 7 : Etat des DB Links
PROMPT ============================================================

CONNECT HR_CENTRAL/Welcome1@pdb1
SELECT 'PDB1' AS pdb, DB_LINK, USERNAME, HOST FROM ALL_DB_LINKS ORDER BY DB_LINK;

CONNECT HR_EMEA/Welcome1@pdb2
SELECT 'PDB2' AS pdb, DB_LINK, USERNAME, HOST FROM ALL_DB_LINKS ORDER BY DB_LINK;

CONNECT HR_APAC/Welcome1@pdb3
SELECT 'PDB3' AS pdb, DB_LINK, USERNAME, HOST FROM ALL_DB_LINKS ORDER BY DB_LINK;


-- ============================================================
-- RÉSUMÉ FINAL
-- ============================================================
CONNECT HR_CENTRAL/Welcome1@pdb1

PROMPT ============================================================
PROMPT RESUME FINAL
PROMPT ============================================================

SELECT
    'Total employes source'     AS indicateur,
    COUNT(*) || ' employes'     AS valeur
FROM HR.EMPLOYEES
UNION ALL
SELECT 'Employes AMER (PDB1)',  COUNT(*) || ' employes' FROM HR_AMER.EMPLOYEES_AMER
UNION ALL
SELECT 'Employes EMEA (PDB2)',  COUNT(*) || ' employes' FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2
UNION ALL
SELECT 'Employes APAC (PDB3)',  COUNT(*) || ' employes' FROM HR_APAC.EMPLOYEES_APAC@LNK_PDB3
UNION ALL
SELECT 'Regions actives',       COUNT(DISTINCT REGION_NAME) || ' regions'
       FROM HR_CENTRAL.MV_HEADCOUNT_REGION
UNION ALL
SELECT 'Departements actifs',   COUNT(DISTINCT DEPARTMENT_NAME) || ' departements'
       FROM HR_CENTRAL.MV_HEADCOUNT_DEPT;

COMMIT;
