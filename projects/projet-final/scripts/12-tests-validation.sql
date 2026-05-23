-- =============================================================================
-- SCRIPT 12 : TESTS ET VALIDATION COMPLETE DE LA PLATEFORME
-- =============================================================================
-- Projet Final : Plateforme décisionnelle distribuée Oracle 23ai Free
-- Auteur       : Equipe Projet
-- Date         : 2026
-- Description  : Suite complète de tests de validation pour vérifier :
--                1. Cohérence des données (counts, sums source vs fragments)
--                2. Sécurité (absence de salary dans les fragments régionaux)
--                3. Fraîcheur des MVs (staleness, last_refresh)
--                4. Sanité des KPIs (valeurs non nulles, logique métier)
--                5. Validations croisées (DB Links fonctionnels)
--                6. Performance (temps d'exécution des requêtes clés)
--
-- Convention résultats :
--   PASS : le test est réussi
--   FAIL : le test a échoué — investigation requise
--   WARN : résultat inattendu, vérification recommandée
--
-- Ordre        : Exécuter après 11-sh-analytics.sql (tous les objets créés)
-- =============================================================================

CONNECT oe_us/Welcome1@pdb1

-- =============================================================================
-- SECTION 1 : TESTS DE COHERENCE DES FRAGMENTS OE
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 1 : COHERENCE FRAGMENTATION OE
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 1.1 : Total clients = somme des fragments
SELECT
    'TEST 1.1 - Coherence clients OE' AS test_name,
    src.nb_source,
    frags.nb_fragments,
    CASE WHEN src.nb_source = frags.nb_fragments
         THEN 'PASS' ELSE 'FAIL' END  AS resultat,
    frags.nb_fragments - src.nb_source AS ecart
FROM (
    SELECT COUNT(*) AS nb_source FROM oe.customers
) src
CROSS JOIN (
    SELECT
        (SELECT COUNT(*) FROM oe_us.customers_us)
        + (SELECT COUNT(*) FROM oe_eu.customers_eu@link_pdb2)
        + (SELECT COUNT(*) FROM oe_as.customers_as@link_pdb3)
        AS nb_fragments
    FROM dual
) frags;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 1.2 : Total commandes = somme des fragments
SELECT
    'TEST 1.2 - Coherence commandes OE' AS test_name,
    src.nb_source,
    frags.nb_fragments,
    CASE WHEN src.nb_source = frags.nb_fragments
         THEN 'PASS' ELSE 'FAIL' END  AS resultat
FROM (
    SELECT COUNT(*) AS nb_source FROM oe.orders
) src
CROSS JOIN (
    SELECT
        (SELECT COUNT(*) FROM oe_us.orders_us)
        + (SELECT COUNT(*) FROM oe_eu.orders_eu@link_pdb2)
        + (SELECT COUNT(*) FROM oe_as.orders_as@link_pdb3)
        AS nb_fragments
    FROM dual
) frags;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 1.3 : CA total = somme CA fragments (tolérance 0.01)
SELECT
    'TEST 1.3 - Coherence CA total OE' AS test_name,
    ROUND(src.ca_source, 2)            AS ca_source,
    ROUND(frags.ca_fragments, 2)       AS ca_fragments,
    CASE WHEN ABS(src.ca_source - frags.ca_fragments) < 0.01
         THEN 'PASS' ELSE 'FAIL' END  AS resultat,
    ROUND(frags.ca_fragments - src.ca_source, 2) AS ecart
FROM (
    SELECT SUM(order_total) AS ca_source FROM oe.orders
) src
CROSS JOIN (
    SELECT
        (SELECT SUM(order_total) FROM oe_us.orders_us)
        + (SELECT SUM(order_total) FROM oe_eu.orders_eu@link_pdb2)
        + (SELECT SUM(order_total) FROM oe_as.orders_as@link_pdb3)
        AS ca_fragments
    FROM dual
) frags;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 1.4 : Pas de chevauchement entre fragments (customer_id unique)
-- IMPORTANT : INTERSECT a une priorité plus haute que UNION ALL en SQL Oracle.
-- Sans parenthèses, "A INTERSECT B UNION ALL C INTERSECT D" serait interprété
-- comme "(A INTERSECT B) UNION ALL (C INTERSECT D)" ce qui est incorrect ici.
-- On utilise trois sous-requêtes distinctes pour compter les chevauchements.
SELECT
    'TEST 1.4 - Pas de chevauchement clients' AS test_name,
    (
        SELECT COUNT(*) FROM (
            SELECT customer_id FROM oe_us.customers_us
            INTERSECT
            SELECT customer_id FROM oe_eu.customers_eu@link_pdb2
        )
    ) +
    (
        SELECT COUNT(*) FROM (
            SELECT customer_id FROM oe_us.customers_us
            INTERSECT
            SELECT customer_id FROM oe_as.customers_as@link_pdb3
        )
    ) +
    (
        SELECT COUNT(*) FROM (
            SELECT customer_id FROM oe_eu.customers_eu@link_pdb2
            INTERSECT
            SELECT customer_id FROM oe_as.customers_as@link_pdb3
        )
    ) AS doublons_detectes,
    CASE WHEN (
        (
            SELECT COUNT(*) FROM (
                SELECT customer_id FROM oe_us.customers_us
                INTERSECT
                SELECT customer_id FROM oe_eu.customers_eu@link_pdb2
            )
        ) +
        (
            SELECT COUNT(*) FROM (
                SELECT customer_id FROM oe_us.customers_us
                INTERSECT
                SELECT customer_id FROM oe_as.customers_as@link_pdb3
            )
        ) +
        (
            SELECT COUNT(*) FROM (
                SELECT customer_id FROM oe_eu.customers_eu@link_pdb2
                INTERSECT
                SELECT customer_id FROM oe_as.customers_as@link_pdb3
            )
        )
    ) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM dual;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 1.5 : Cohérence vue globale vs MV
SELECT
    'TEST 1.5 - Vue globale vs MV orders' AS test_name,
    vue.nb_vue,
    mv.nb_mv,
    CASE WHEN vue.nb_vue = mv.nb_mv THEN 'PASS' ELSE 'WARN' END AS resultat
FROM (SELECT COUNT(*) AS nb_vue FROM oe_ct.global_orders)       vue
CROSS JOIN (SELECT COUNT(*) AS nb_mv FROM oe_ct.mv_orders_global) mv;
-- =============================================================================
-- SECTION 2 : TESTS DE COHERENCE DES FRAGMENTS HR
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 2 : COHERENCE FRAGMENTATION HR
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 2.1 : Total employés = somme des fragments régionaux
SELECT
    'TEST 2.1 - Coherence employes HR' AS test_name,
    src.nb_source,
    frags.nb_fragments,
    CASE WHEN src.nb_source = frags.nb_fragments
         THEN 'PASS' ELSE 'FAIL' END  AS resultat
FROM (
    SELECT COUNT(*) AS nb_source FROM hr.employees
) src
CROSS JOIN (
    SELECT
        (SELECT COUNT(*) FROM hr_amer.employees_amer)
        + (SELECT COUNT(*) FROM hr_emea.employees_emea@link_pdb2)
        + (SELECT COUNT(*) FROM hr_apac.employees_apac@link_pdb3)
        AS nb_fragments
    FROM dual
) frags;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 2.2 : HR_CENTRAL contient bien tous les employés
SELECT
    'TEST 2.2 - HR_CENTRAL = source complete' AS test_name,
    src.nb_source,
    central.nb_central,
    CASE WHEN src.nb_source = central.nb_central
         THEN 'PASS' ELSE 'FAIL' END  AS resultat
FROM (SELECT COUNT(*) AS nb_source FROM hr.employees) src
CROSS JOIN (SELECT COUNT(*) AS nb_central FROM hr_central.employees_full) central;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 2.3 : Pas de chevauchement entre fragments HR
-- Même correction que Test 1.4 : INTERSECT a priorité sur UNION ALL.
-- Trois paires distinctes pour compter correctement les doublons.
SELECT
    'TEST 2.3 - Pas de chevauchement employes' AS test_name,
    (
        SELECT COUNT(*) FROM (
            SELECT employee_id FROM hr_amer.employees_amer
            INTERSECT
            SELECT employee_id FROM hr_emea.employees_emea@link_pdb2
        )
    ) +
    (
        SELECT COUNT(*) FROM (
            SELECT employee_id FROM hr_amer.employees_amer
            INTERSECT
            SELECT employee_id FROM hr_apac.employees_apac@link_pdb3
        )
    ) +
    (
        SELECT COUNT(*) FROM (
            SELECT employee_id FROM hr_emea.employees_emea@link_pdb2
            INTERSECT
            SELECT employee_id FROM hr_apac.employees_apac@link_pdb3
        )
    ) AS doublons_detectes,
    CASE WHEN (
        (
            SELECT COUNT(*) FROM (
                SELECT employee_id FROM hr_amer.employees_amer
                INTERSECT
                SELECT employee_id FROM hr_emea.employees_emea@link_pdb2
            )
        ) +
        (
            SELECT COUNT(*) FROM (
                SELECT employee_id FROM hr_amer.employees_amer
                INTERSECT
                SELECT employee_id FROM hr_apac.employees_apac@link_pdb3
            )
        ) +
        (
            SELECT COUNT(*) FROM (
                SELECT employee_id FROM hr_emea.employees_emea@link_pdb2
                INTERSECT
                SELECT employee_id FROM hr_apac.employees_apac@link_pdb3
            )
        )
    ) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM dual;
-- =============================================================================
-- SECTION 3 : TESTS DE SECURITE — DONNEES SALARIALES
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 3 : SECURITE DONNEES SALARIALES
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 3.1 : Vérifier que salary N'EXISTE PAS dans HR_EMEA (EMEA)
DECLARE
    v_count  NUMBER;
    v_result VARCHAR2(10);
BEGIN
    BEGIN
        EXECUTE IMMEDIATE
            'SELECT COUNT(*) FROM all_tab_columns@link_pdb2 '
            || 'WHERE owner = ''HR_EMEA'' '
            || 'AND table_name = ''EMPLOYEES_EMEA'' '
            || 'AND column_name = ''SALARY'''
        INTO v_count;
        v_result := CASE WHEN v_count = 0 THEN 'PASS' ELSE 'FAIL' END;
    EXCEPTION WHEN OTHERS THEN
        v_result := 'ERROR: ' || SQLERRM;
    END;
    DBMS_OUTPUT.PUT_LINE('TEST 3.1 - Salary absent EMEA : ' || v_result);
END;
/

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 3.2 : Vérifier que salary N'EXISTE PAS dans HR_APAC
DECLARE
    v_count  NUMBER;
    v_result VARCHAR2(10);
BEGIN
    BEGIN
        EXECUTE IMMEDIATE
            'SELECT COUNT(*) FROM all_tab_columns@link_pdb3 '
            || 'WHERE owner = ''HR_APAC'' '
            || 'AND table_name = ''EMPLOYEES_APAC'' '
            || 'AND column_name = ''SALARY'''
        INTO v_count;
        v_result := CASE WHEN v_count = 0 THEN 'PASS' ELSE 'FAIL' END;
    EXCEPTION WHEN OTHERS THEN
        v_result := 'ERROR: ' || SQLERRM;
    END;
    DBMS_OUTPUT.PUT_LINE('TEST 3.2 - Salary absent APAC : ' || v_result);
END;
/

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 3.3 : salary PRESENT dans HR_CENTRAL
SELECT
    'TEST 3.3 - Salary present HR_CENTRAL' AS test_name,
    COUNT(*) AS nb_avec_salary,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   hr_central.employees_full
WHERE  salary IS NOT NULL;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 3.4 : salary PRESENT dans HR_AMER
SELECT
    'TEST 3.4 - Salary present HR_AMER' AS test_name,
    COUNT(*) AS nb_avec_salary,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   hr_amer.employees_amer
WHERE  salary IS NOT NULL;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 3.5 : Vérifier que global_employees_full N'est PAS accessible à OE_RO
-- NOTE : Une requête directe exécutée en tant que SYSDBA retournerait toujours
--        des données (SYSDBA contourne les contrôles d'accès), rendant le test
--        inutile. On utilise user_tab_privs pour vérifier programmatiquement
--        que OE_RO n'a AUCUN privilège SELECT sur cette vue.
SELECT
    'TEST 3.5 - Securite global_employees_full' AS test_name,
    COUNT(*) AS nb_privs_oe_ro,
    CASE WHEN COUNT(*) = 0
         THEN 'PASS - OE_RO n a aucun acces a global_employees_full'
         ELSE 'FAIL - OE_RO a un acces non autorise'
    END AS resultat
FROM user_tab_privs
WHERE grantee   = 'OE_RO'
AND   table_name = 'GLOBAL_EMPLOYEES_FULL'
AND   privilege  = 'SELECT';
-- =============================================================================
-- SECTION 4 : TESTS DE FRAICHEUR DES MVs
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 4 : FRAICHEUR DES VUES MATERIALISEES
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 4.1 : Aucune MV ne doit être UNUSABLE
SELECT
    'TEST 4.1 - MVs UNUSABLE' AS test_name,
    COUNT(*) AS nb_unusable,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   user_mviews
WHERE  compile_state = 'UNUSABLE'
AND    owner IN ('OE_CT','HR_CENTRAL','SH_CT');
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 4.2 : MVs rafraîchies dans les 10 dernières minutes
SELECT
    owner || '.' || mview_name              AS mv_name,
    last_refresh_date,
    staleness,
    CASE WHEN staleness = 'FRESH'           THEN 'PASS'
         WHEN staleness = 'STALE'           THEN 'WARN - données périmées'
         WHEN staleness = 'UNUSABLE'        THEN 'FAIL'
         ELSE                                    'INFO: ' || staleness
    END                                     AS resultat,
    ROUND((SYSDATE - last_refresh_date) * 24 * 60, 1) AS min_depuis_refresh
FROM   user_mviews
WHERE  owner IN ('OE_CT','HR_CENTRAL','SH_CT','OE_EU','OE_AS')
ORDER  BY owner, mview_name;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 4.3 : Jobs Scheduler actifs
SELECT
    'TEST 4.3 - Jobs actifs' AS test_name,
    COUNT(*) AS nb_jobs_actifs,
    CASE WHEN COUNT(*) >= 5 THEN 'PASS' ELSE 'WARN' END AS resultat
FROM   user_scheduler_jobs
WHERE  enabled = 'TRUE'
AND    (job_name LIKE 'JOB_REFRESH%' OR job_name LIKE 'JOB_MONITOR%');
-- =============================================================================
-- SECTION 5 : TESTS DE SANITE DES KPIs
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 5 : SANITE DES KPIs
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.1 : v_ca_par_region retourne 3 régions avec CA > 0
SELECT
    'TEST 5.1 - CA positif par région' AS test_name,
    COUNT(*) AS nb_regions_avec_ca,
    CASE WHEN COUNT(*) >= 3 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   oe_ct.v_ca_par_region
WHERE  ca_total > 0;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.2 : Top 10 produits a bien 10 lignes
SELECT
    'TEST 5.2 - Top 10 produits' AS test_name,
    COUNT(*) AS nb_lignes,
    CASE WHEN COUNT(*) = 10 THEN 'PASS' ELSE 'WARN' END AS resultat
FROM   oe_ct.v_top10_produits;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.3 : Top 10 clients a bien 10 lignes
SELECT
    'TEST 5.3 - Top 10 clients' AS test_name,
    COUNT(*) AS nb_lignes,
    CASE WHEN COUNT(*) = 10 THEN 'PASS' ELSE 'WARN' END AS resultat
FROM   oe_ct.v_top10_clients;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.4 : Effectifs totaux cohérents
WITH agg AS (
    SELECT SUM(nb_employes) AS total_global FROM hr_central.v_effectif_region
), src AS (
    SELECT COUNT(*) AS source_total FROM hr.employees
)
SELECT
    'TEST 5.4 - Effectifs totaux HR' AS test_name,
    agg.total_global,
    src.source_total,
    CASE WHEN agg.total_global = src.source_total
         THEN 'PASS' ELSE 'FAIL' END  AS resultat
FROM agg, src;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.5 : Pourcentages CA somment à 100%
SELECT
    'TEST 5.5 - Pct CA = 100%' AS test_name,
    ROUND(SUM(pct_ca_total), 2) AS somme_pct,
    CASE WHEN ROUND(SUM(pct_ca_total), 0) = 100
         THEN 'PASS' ELSE 'WARN' END  AS resultat
FROM   oe_ct.v_ca_par_region;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.6 : Évolution mensuelle sans trous temporels majeurs
SELECT
    'TEST 5.6 - Nb mois dans evolution' AS test_name,
    COUNT(*) AS nb_mois,
    CASE WHEN COUNT(*) >= 12 THEN 'PASS' ELSE 'WARN' END AS resultat
FROM   oe_ct.v_evolution_mensuelle;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 5.7 : SH analytics - ventes par canal non nulles
SELECT
    'TEST 5.7 - Ventes SH par canal' AS test_name,
    COUNT(DISTINCT channel_id)        AS nb_canaux,
    CASE WHEN COUNT(DISTINCT channel_id) >= 3 THEN 'PASS' ELSE 'WARN' END AS resultat
FROM   sh_ct.v_ventes_par_canal;
-- =============================================================================
-- SECTION 6 : TESTS DE VALIDATION CROISEE DB LINKS
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 6 : VALIDATION DB LINKS
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 6.1 : DB Link PDB1→PDB2 fonctionnel
SELECT
    'TEST 6.1 - DB Link PDB1->PDB2' AS test_name,
    COUNT(*) AS test_count,
    CASE WHEN COUNT(*) = 1 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   dual@link_pdb2;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 6.2 : DB Link PDB1→PDB3 fonctionnel
SELECT
    'TEST 6.2 - DB Link PDB1->PDB3' AS test_name,
    COUNT(*) AS test_count,
    CASE WHEN COUNT(*) = 1 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   dual@link_pdb3;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 6.3 : Accès aux tables distantes PDB2
SELECT
    'TEST 6.3 - Acces tables PDB2' AS test_name,
    COUNT(*) AS nb_clients_eu,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   oe_eu.customers_eu@link_pdb2;
COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 6.4 : Accès aux tables distantes PDB3
SELECT
    'TEST 6.4 - Acces tables PDB3' AS test_name,
    COUNT(*) AS nb_clients_as,
    CASE WHEN COUNT(*) > 0 THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM   oe_as.customers_as@link_pdb3;
-- =============================================================================
-- SECTION 7 : TESTS DE PERFORMANCE (BASELINE)
-- =============================================================================

PROMPT ================================================================
PROMPT TEST SUITE 7 : PERFORMANCE (BASELINE)
PROMPT ================================================================

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 7.1 : Requête sur MV vs vue temps réel
DECLARE
    v_start   TIMESTAMP;
    v_end     TIMESTAMP;
    v_dur_mv  INTERVAL DAY TO SECOND;
    v_dur_vue INTERVAL DAY TO SECOND;
    v_count   NUMBER;
BEGIN
    -- Test avec MV (doit être rapide)
    v_start := SYSTIMESTAMP;
    SELECT COUNT(*) INTO v_count FROM oe_ct.mv_orders_global;
    v_end := SYSTIMESTAMP;
    v_dur_mv := v_end - v_start;
-- Test avec vue temps réel (peut être plus lent)
    v_start := SYSTIMESTAMP;
    SELECT COUNT(*) INTO v_count FROM oe_ct.global_orders;
    v_end := SYSTIMESTAMP;
    v_dur_vue := v_end - v_start;

    DBMS_OUTPUT.PUT_LINE('TEST 7.1 - Performance :');
    DBMS_OUTPUT.PUT_LINE('  MV mv_orders_global : ' || v_dur_mv);
    DBMS_OUTPUT.PUT_LINE('  Vue global_orders   : ' || v_dur_vue);
    DBMS_OUTPUT.PUT_LINE('  Résultat : '
        || CASE WHEN v_dur_mv <= v_dur_vue THEN 'PASS (MV plus rapide)'
                ELSE 'WARN (Vue plus rapide - MV peut nécessiter refresh)' END);
END;
/

COMMIT;

BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb2'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK link_pdb3'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- Test 7.2 : Requête KPI CA par région
DECLARE
    v_start TIMESTAMP;
    v_end   TIMESTAMP;
    v_count NUMBER;
BEGIN
    v_start := SYSTIMESTAMP;
    SELECT COUNT(*) INTO v_count FROM oe_ct.v_ca_par_region;
    v_end := SYSTIMESTAMP;
    DBMS_OUTPUT.PUT_LINE('TEST 7.2 - KPI v_ca_par_region : '
        || (v_end - v_start)
        || ' (' || v_count || ' lignes)');
END;
/

-- =============================================================================
-- SECTION 8 : RESUME GLOBAL DES TESTS
-- =============================================================================

PROMPT ================================================================
PROMPT RESUME GLOBAL
PROMPT ================================================================

-- Compter les objets créés
-- NOTE : parenthèses ajoutées pour corriger la précédence AND/OR en SQL.
-- Sans parenthèses, le OR aurait une précédence inférieure à AND, provoquant
-- un regroupement inattendu et un décompte incorrect.
SELECT 'Tables fragments OE'   AS categorie, COUNT(*) AS nb
FROM   all_tables
WHERE  (owner IN ('OE_US','OE_CT')
        AND    table_name LIKE '%\_US' ESCAPE '\')
OR     (owner = 'OE_CT' AND table_name LIKE 'REF\_%' ESCAPE '\')
UNION ALL
SELECT 'Tables fragments HR',   COUNT(*)
FROM   all_tables
WHERE  owner IN ('HR_CENTRAL','HR_AMER')
AND    table_name LIKE 'EMPLOYEES%'
UNION ALL
SELECT 'Vues globales',          COUNT(*)
FROM   all_views
WHERE  owner IN ('OE_CT','HR_CENTRAL','SH_CT')
AND    view_name LIKE 'GLOBAL\_%' ESCAPE '\'
UNION ALL
SELECT 'Vues KPI',               COUNT(*)
FROM   all_views
WHERE  owner IN ('OE_CT','HR_CENTRAL','SH_CT')
AND    view_name LIKE 'V\_%' ESCAPE '\'
UNION ALL
SELECT 'Vues materialisees',     COUNT(*)
FROM   user_mviews
WHERE  owner IN ('OE_CT','HR_CENTRAL','SH_CT','OE_EU','OE_AS')
UNION ALL
SELECT 'Jobs Scheduler actifs',  COUNT(*)
FROM   user_scheduler_jobs
WHERE  enabled = 'TRUE';

SELECT 'VALIDATION TERMINEE - Verifiez les resultats FAIL ci-dessus' AS statut
FROM   dual;
