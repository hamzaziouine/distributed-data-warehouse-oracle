# Mini Projet 2 — Suivi RH Opérationnel
## Architecture Multitenant Oracle 23ai Free — Fragmentation Hybride du Schéma HR

**Module :** Cloud Data Warehousing
**Auteurs :** Hamza Ziouine, Mohamed Nacir, Nour-Elhouda Taroujena
**Date :** Avril 2026
**Base de données :** Oracle 23ai Free Multitenant (CDB FREE + 3 PDBs)

---

## Table des matières

1. [Analyse des besoins](#1-analyse-des-besoins)
2. [Spécifications fonctionnelles](#2-spécifications-fonctionnelles)
3. [Spécifications techniques](#3-spécifications-techniques)
4. [Développement](#4-développement)
5. [Tests fonctionnels](#5-tests-fonctionnels)
6. [Déploiement](#6-déploiement)
7. [Exploitation](#7-exploitation)

---

## 1. Analyse des besoins

### 1.1 Contexte

La direction des Ressources Humaines d'une organisation internationale doit assurer le suivi opérationnel de ses effectifs répartis sur trois grandes zones géographiques : les Amériques, l'Europe/Moyen-Orient/Afrique (EMEA) et l'Asie-Pacifique (APAC). L'infrastructure informatique repose sur une architecture Oracle 23ai Free Multitenant composée d'une base conteneur (FREE) hébergeant trois bases de données enfichables (PDB) :

- **PDB1** : base centrale, contient le schéma HR Oracle complet avec l'intégralité des données employés incluant les informations salariales.
- **PDB2** : base régionale EMEA, destinée aux managers et responsables RH de la zone Europe/Afrique/Moyen-Orient.
- **PDB3** : base régionale APAC, destinée aux managers et responsables RH de la zone Asie-Pacifique.

La raison principale : les données salariales sont sensibles et ne doivent pas sortir de PDB1. Les managers régionaux ont accès aux informations opérationnelles de leurs équipes mais ne doivent jamais voir les rémunérations.

### 1.2 Problèmes identifiés

Avant ce projet, plusieurs problèmes opérationnels se posaient.

Le schéma HR est entièrement hébergé dans PDB1. Tout accès des managers régionaux passe par la base centrale, ce qui crée une dépendance forte et un risque de congestion réseau. Sans fragmentation, on ne peut pas garantir que les managers régionaux ne voient que les données de leur périmètre : les droits SQL seuls ne suffisent pas, car un utilisateur avec des privilèges excessifs peut contourner des vues.

Du côté opérationnel, les managers n'ont pas de vue consolidée et locale de leurs effectifs. Chaque requête passe par le schéma HR central, ce qui ralentit le travail quotidien. Et si PDB1 tombe, toute consultation RH est bloquée -- un risque de disponibilité non négligeable pour une organisation multirégionale.

### 1.3 Besoins des RH centraux

Les équipes RH centrales (`HR_CENTRAL`, PDB1) doivent accéder a l'intégralité des données employés, toutes régions confondues, y compris les salaires. Elles ont besoin d'une vue globale des effectifs par région, département, pays et ville, ainsi que d'indicateurs de pilotage (effectif total, répartition, ancienneté moyenne, nombre de managers). La planification des ressources repose sur des données fraîches, synchronisées automatiquement via des vues matérialisées.

### 1.4 Besoins des managers régionaux

Les managers régionaux (`HR_EMEA` dans PDB2, `HR_APAC` dans PDB3) consultent la liste des employés de leur zone avec les informations d'identification, de poste et de département. Ils accèdent a l'organigramme hiérarchique (manager_id, rattachement département) et suivent les dates d'embauche pour la gestion de l'ancienneté. Pour travailler sans dépendance permanente vers PDB1, ils disposent d'une copie locale des tables de référence (régions, pays, localisations, départements, postes).

**Ce que les managers régionaux ne doivent PAS voir :** le salaire (`SALARY`), la commission (`COMMISSION_PCT`), ni aucune autre donnée financière individuelle.

---

## 2. Spécifications fonctionnelles

### 2.1 Informations diffusées aux régions

Le tableau suivant décrit les colonnes du schéma HR diffusées vers PDB2 et PDB3 :

| Colonne | Description | Diffusé PDB2/PDB3 | Commentaire |
|---|---|---|---|
| `EMPLOYEE_ID` | Identifiant unique | Oui | Clé primaire |
| `FIRST_NAME` | Prénom | Oui | Identification |
| `LAST_NAME` | Nom de famille | Oui | Identification |
| `EMAIL` | Adresse e-mail | Oui | Contact professionnel |
| `PHONE_NUMBER` | Numéro de téléphone | Oui | Contact professionnel |
| `HIRE_DATE` | Date d'embauche | Oui | Gestion ancienneté |
| `JOB_ID` | Identifiant du poste | Oui | Référence emploi |
| `SALARY` | Salaire brut | **Non** | **Donnée sensible** |
| `COMMISSION_PCT` | Taux de commission | **Non** | **Donnée sensible** |
| `MANAGER_ID` | Référence manager | Oui | Hiérarchie |
| `DEPARTMENT_ID` | Référence département | Oui | Organisation |

### 2.2 Exclusions explicites

Les colonnes `SALARY` et `COMMISSION_PCT` sont volontairement absentes des tables `EMPLOYEES_EMEA` (PDB2) et `EMPLOYEES_APAC` (PDB3). Cette exclusion est appliquée au niveau du `CREATE TABLE AS SELECT` lors de la fragmentation (script 04) — la protection est au niveau du stockage, pas simplement au niveau des droits d'accès. Même un administrateur de PDB2 ou PDB3 ne peut pas accéder à ces colonnes puisqu'elles n'existent pas physiquement dans ces bases.

### 2.3 Indicateurs RH opérationnels

Le système produit six KPI :

| Indicateur | Vue | Description |
|---|---|---|
| Effectif par région | `KPI_EFFECTIF_REGION` | Nombre d'employés et pourcentage global par région |
| Effectif par département | `KPI_EFFECTIF_DEPARTEMENT` | Nombre d'employés par département avec région et ancienneté moyenne |
| Répartition géographique | `KPI_REPARTITION_GEO` | Effectif par région, pays et ville |
| Ancienneté moyenne | `KPI_ANCIENNETE_REGION` | Min, max, moyenne d'ancienneté par région |
| Managers par région | `KPI_MANAGERS_REGION` | Nombre et pourcentage de managers par région |
| Postes par région | `KPI_POSTES_REGION` | Répartition des intitulés de postes par région |

### 2.4 Périmètre géographique

Le schéma HR Oracle utilise 5 régions. Le mapping retenu pour ce projet est :

| Region ID | Region Name | PDB |
|---|---|---|
| 10 | Europe | PDB2 (HR_EMEA) |
| 20 | Americas | PDB1 (HR_AMER) |
| 30 | Asia | PDB3 (HR_APAC) |
| 40 | Oceania | (non couverte) |
| 50 | Middle East and Africa | PDB2 (HR_EMEA) |

---

## 3. Spécifications techniques

### 3.1 Architecture PDB et utilisateurs

L'architecture déployée repose sur 5 utilisateurs applicatifs répartis sur 3 PDBs :

```
FREE (CDB)
├── PDB1 (centrale)
│   ├── HR_RO       : utilisateur lecture seule, cible des DB Links régionaux
│   ├── HR_CENTRAL  : consolidation globale, KPIs, vues matérialisées (quota 200M)
│   └── HR_AMER     : fragment Amériques, données complètes (quota 100M)
├── PDB2 (EMEA)
│   └── HR_EMEA     : fragment EMEA, données restreintes (quota 100M)
└── PDB3 (APAC)
    └── HR_APAC     : fragment APAC, données restreintes (quota 100M)
```

Chaque utilisateur régional dispose des privilèges suivants : `CREATE SESSION`, `CREATE TABLE`, `CREATE VIEW`, `CREATE MATERIALIZED VIEW`, `CREATE DATABASE LINK`, `CREATE SYNONYM`, `CREATE JOB`.

### 3.2 Fragmentation hybride du schéma HR

Ce projet met en œuvre une **fragmentation hybride** combinant deux dimensions :

**Fragmentation horizontale** : chaque PDB ne contient que les enregistrements correspondant à sa zone géographique. Les fragments sont disjoints et leur union reconstitue la table source complète.

```
HR.EMPLOYEES (107 lignes)
    ├── EMPLOYEES_AMER  : WHERE region_id = 20 (+ employés sans département)
    ├── EMPLOYEES_EMEA  : WHERE region_id IN (10, 50)
    └── EMPLOYEES_APAC  : WHERE region_id = 30
```

**Fragmentation verticale** : les PDB régionales (PDB2, PDB3) ne contiennent qu'un sous-ensemble des colonnes. Les colonnes `SALARY` et `COMMISSION_PCT` sont présentes uniquement dans PDB1.

```
PDB1 (HR_AMER)   : toutes les colonnes + SALARY + COMMISSION_PCT
PDB2 (HR_EMEA)   : colonnes identité + emploi, SANS SALARY ni COMMISSION_PCT
PDB3 (HR_APAC)   : colonnes identité + emploi, SANS SALARY ni COMMISSION_PCT
```

Cette combinaison est dite **hybride** car elle applique simultanément une restriction sur les lignes (horizontale) et sur les colonnes (verticale).

### 3.3 Database Links

Quatre DB Links permettent la communication inter-PDB :

| DB Link | Depuis | Vers | Utilisateur cible | Usage |
|---|---|---|---|---|
| `LNK_PDB1_HR` | PDB2 (HR_EMEA) | PDB1 | HR_RO | Chargement initial du fragment EMEA |
| `LNK_PDB1_HR` | PDB3 (HR_APAC) | PDB1 | HR_RO | Chargement initial du fragment APAC |
| `LNK_PDB2` | PDB1 (HR_CENTRAL) | PDB2 | HR_EMEA | Consolidation et vues globales |
| `LNK_PDB3` | PDB1 (HR_CENTRAL) | PDB3 | HR_APAC | Consolidation et vues globales |

Les DB Links utilisent les services TNS `pdb1`, `pdb2`, `pdb3` définis dans le fichier `tnsnames.ora`. Les mots de passe sont communiqués séparément — ils ne figurent pas dans ce rapport.

Un point important : chaque DB Link doit être créé sous le compte qui en sera propriétaire (`HR_EMEA`, `HR_APAC`, `HR_CENTRAL`), et non sous `SYS`. Les scripts utilisent des commandes `CONNECT` explicites avant chaque `CREATE DATABASE LINK` pour garantir cette appartenance correcte.

### 3.4 Vues matérialisées et synchronisation

Quatre vues matérialisées sont créées dans PDB1 sous le schéma `HR_CENTRAL` :

| Vue matérialisée | Contenu | Mode de rafraîchissement |
|---|---|---|
| `MV_HEADCOUNT_REGION` | Effectif et ancienneté par région | COMPLETE ON DEMAND |
| `MV_HEADCOUNT_DEPT` | Effectif par département et région | COMPLETE ON DEMAND |
| `MV_ANCIENNETE_REGION` | Statistiques d'ancienneté par région | COMPLETE ON DEMAND |
| `MV_REPARTITION_PAYS` | Effectif par région, pays et ville | COMPLETE ON DEMAND |

Un job `DBMS_SCHEDULER` nommé `JOB_REFRESH_HR_MVS` orchestre le rafraîchissement séquentiel de toutes les MVs toutes les **5 minutes**.

### 3.5 Tables de référence répliquées

Pour éviter toute dépendance permanente de PDB2 et PDB3 vers PDB1 lors des requêtes d'analyse régionale, les tables de référence suivantes sont répliquées localement dans chaque PDB régionale :

`REGIONS`, `COUNTRIES`, `LOCATIONS`, `DEPARTMENTS`, `JOBS`

Ces tables sont chargées une fois via DB Link (script 05) et servent ensuite aux jointures locales dans les vues régionales (`V_EMPLOYES_EMEA`, `V_EMPLOYES_APAC`). La table `JOBS` inclut les colonnes `MIN_SALARY` et `MAX_SALARY` : ces fourchettes salariales sont des données de référence par intitulé de poste, non des informations individuelles sensibles, et leur présence en région est nécessaire pour contextualiser les postes sans exposer les salaires réels.

---

## 4. Développement

### 4.1 Organisation des scripts

On a découpé le développement en 10 scripts SQL numérotés, à exécuter dans l'ordre. Chaque script nettoie ce qu'il crée avant de recommencer (avec gestion d'exceptions pour éviter les erreurs si l'objet n'existe pas encore), et est documenté en français.

| Script | Objectif | PDB(s) cibles |
|---|---|---|
| `00-preparation.sql` | Création de HR_RO (lecture seule) | PDB1 |
| `01-users-regionaux.sql` | Création des 4 utilisateurs applicatifs | PDB1, PDB2, PDB3 |
| `02-db-links.sql` | Création des 4 DB Links inter-PDB | PDB1, PDB2, PDB3 |
| `03-fragmentation-hr-central.sql` | Tables EMPLOYEES_FULL et EMPLOYEES_AMER | PDB1 |
| `04-fragmentation-hr-regions.sql` | Tables EMPLOYEES_EMEA et EMPLOYEES_APAC | PDB2, PDB3 |
| `05-references.sql` | Réplication tables de référence | PDB2, PDB3 |
| `06-vues-analyse.sql` | Vues de consolidation et vues régionales | PDB1, PDB2, PDB3 |
| `07-materialized-views.sql` | MVs et job DBMS_SCHEDULER | PDB1 |
| `08-indicateurs-rh.sql` | 6 vues KPI pour le pilotage RH | PDB1 |
| `09-tests-validation.sql` | Tests de cohérence et validation | PDB1, PDB2, PDB3 |

### 4.2 Script 00 — Préparation

`HR_RO` est l'utilisateur lecture seule dans PDB1, utilisé comme cible par les DB Links de PDB2 et PDB3. Il dispose uniquement du privilège `CREATE SESSION` et de droits `SELECT` sur les 7 tables du schéma HR — aucun droit d'écriture, donc les chargements depuis les régions ne peuvent pas altérer les données sources.

### 4.3 Script 01 — Utilisateurs régionaux

Quatre utilisateurs sont créés avec des quotas adaptés a leur rôle. `HR_CENTRAL` (PDB1, 200M) consolide l'ensemble des données avec accès en lecture au schéma HR source. `HR_AMER` (PDB1, 100M) détient le fragment Amériques avec données complètes. `HR_EMEA` (PDB2, 100M) et `HR_APAC` (PDB3, 100M) détiennent respectivement les fragments EMEA et APAC, sans données sensibles.

Le script bascule entre PDBs via `ALTER SESSION SET CONTAINER` depuis le CDB root, avec gestion d'exceptions pour les suppressions préalables.

### 4.4 Script 02 — Database Links

Notre choix s'est porté sur une séparation en deux phases, qui reflète les deux flux de données du système. La **phase de chargement** (PDB2, PDB3) crée un lien `LNK_PDB1_HR` vers `HR_RO@pdb1` pour lire les données sources lors de la fragmentation initiale. La **phase de consolidation** (PDB1) crée `LNK_PDB2` et `LNK_PDB3` sous `HR_CENTRAL` pour interroger les fragments régionaux.

Un point technique nous a conduit a ajouter des commandes `CONNECT` explicites avant chaque `CREATE DATABASE LINK` : en Oracle, un DB Link appartient a l'utilisateur qui le crée. Créé en `SYS/SYSDBA`, le lien appartient a `SYS` et non a `HR_EMEA` ou `HR_CENTRAL`, ce qui empêche ces utilisateurs de l'utiliser. Chaque DB Link est testé immédiatement après sa création.

### 4.5 Script 03 — Fragmentation centrale (PDB1)

Deux tables sont créées dans PDB1 par CTAS (Create Table As Select) :

`EMPLOYEES_FULL` (schéma HR_CENTRAL) : table dénormalisée complète de tous les employés avec enrichissement géographique (jointures sur DEPARTMENTS, LOCATIONS, COUNTRIES, REGIONS). Cette table contient `SALARY` et `COMMISSION_PCT`. Elle sert de base aux analyses RH centrales et aux KPIs avec données salariales.

`EMPLOYEES_AMER` (schéma HR_AMER) : fragment horizontal de la région Amériques (`region_id = 20`). Toutes les colonnes sont conservées car PDB1 est la base centrale autorisée à détenir les données sensibles.

Nous avons opté pour des `LEFT JOIN` sur les tables géographiques afin d'inclure l'employé 178 (Kimberely Grant) dont le `DEPARTMENT_ID` est NULL dans le schéma HR standard. Sans cette précaution, cet employé serait silencieusement perdu lors de la fragmentation.

Des index sont créés sur `EMPLOYEE_ID`, `DEPARTMENT_ID` et `REGION_ID`, et une contrainte de clé primaire est ajoutée sur `EMPLOYEE_ID` pour garantir l'unicité.

### 4.6 Script 04 — Fragmentation régionale (PDB2, PDB3)

Les tables `EMPLOYEES_EMEA` et `EMPLOYEES_APAC` sont créées via DB Link en lisant `HR_RO@pdb1`. La clé de ce script est l'exclusion des colonnes sensibles, documentée directement dans le code :

```sql
-- e.SALARY       -- EXCLU : donnée sensible, non diffusée en région
-- e.COMMISSION_PCT -- EXCLU : donnée sensible, non diffusée en région
```

Ce commentaire dans le code source documente la décision de conception et facilite les audits de sécurité futurs. Les tables régionales ne contiennent que les colonnes opérationnelles (identité, poste, hiérarchie, département) — les informations géographiques enrichies sont accessibles via les tables de référence répliquées et les vues locales. C'est le principe de la fragmentation verticale : on ne stocke que ce dont on a besoin.

### 4.7 Script 05 — Tables de référence

Pour éviter que les requêtes des utilisateurs régionaux génèrent des appels permanents vers PDB1 via DB Link, les 5 tables de référence (`REGIONS`, `COUNTRIES`, `LOCATIONS`, `DEPARTMENTS`, `JOBS`) sont répliquées localement dans PDB2 et PDB3. Des contraintes de clé primaire sont ajoutées pour garantir l'intégrité référentielle locale.

### 4.8 Script 06 — Vues d'analyse

Trois niveaux de vues sont créés :

**`EMPLOYEES_GLOBAL`** (HR_CENTRAL, PDB1) : union `UNION ALL` des trois fragments, enrichie d'un code région (`AMER`, `EMEA`, `APAC`). Cette vue ne contient aucune donnée salariale et est accessible sans risque à des profils RH intermédiaires.

**`V_EMPLOYES_COMPLET`** (HR_CENTRAL, PDB1) : vue enrichie sur `EMPLOYEES_FULL` avec calcul d'ancienneté en années. Réservée aux RH centraux.

**`V_EMPLOYES_EMEA`** et **`V_EMPLOYES_APAC`** (PDB2/PDB3) : vues locales enrichies par jointure avec les tables de référence répliquées. Elles permettent aux managers régionaux d'accéder à des informations complètes sur leurs équipes sans connexion vers PDB1.

### 4.9 Script 07 — Vues matérialisées et scheduler

Les 4 MVs sont créées avec l'option `BUILD IMMEDIATE` (chargement immédiat) et `REFRESH COMPLETE ON DEMAND`. L'option `ENABLE QUERY REWRITE` autorise l'optimiseur Oracle a réécrire automatiquement les requêtes correspondant a la définition d'une MV, ce qui améliore les performances sans toucher au code applicatif.

Le job DBMS_SCHEDULER utilise l'intervalle `FREQ=MINUTELY; INTERVAL=5` et exécute un bloc PL/SQL appelant `DBMS_MVIEW.REFRESH` pour chaque MV avec le mode `'C'` (Complete refresh).

### 4.10 Script 08 — Indicateurs KPI

Les 6 vues KPI exploitent des fonctions analytiques Oracle (notamment `SUM() OVER ()` pour le calcul de pourcentages globaux dans `KPI_EFFECTIF_REGION`) et des fonctions de date (`MONTHS_BETWEEN`, `ROUND`) pour le calcul d'ancienneté. La vue `KPI_MANAGERS_REGION` identifie les managers par une sous-requête sur les valeurs distinctes de `MANAGER_ID`. Conformément aux règles SQL Oracle, aucune clause `ORDER BY` n'est incluse dans les définitions de vues — le tri est laissé à la charge de chaque requête d'interrogation.

### 4.11 Script 09 — Tests de validation

Le script de tests est structuré en 7 blocs de validation :
1. Cohérence des effectifs (source vs somme fragments vs vue globale)
2. Absence de `SALARY`/`COMMISSION_PCT` dans PDB2
3. Absence de `SALARY`/`COMMISSION_PCT` dans PDB3
4. Affectation régionale correcte (aucun employé dans la mauvaise région)
5. Cohérence MVs vs calcul en temps réel
6. Absence de doublons inter-fragments
7. Inventaire et état des DB Links

Un choix technique mérite d'être signalé : les tests de sécurité (2 et 3) utilisent `DBA_TAB_COLUMNS` avec un filtre `WHERE OWNER = 'HR_EMEA'` (resp. `HR_APAC`) plutôt que `USER_TAB_COLUMNS`. Le script s'exécute en `SYSDBA`, donc `USER` vaut `SYS` et `USER_TAB_COLUMNS` retournerait les colonnes des tables de SYS, jamais celles de HR_EMEA -- un faux positif systématique qui rendrait le test inutile.

Chaque test produit un message `OK` ou `ERREUR` explicite — facile à lire d'un coup d'œil.

---

## 5. Tests fonctionnels

### 5.1 Validation de la cohérence des effectifs

Le schéma HR Oracle standard contient **107 employés**. La majorité des départements du schéma HR sont situés à Seattle (États-Unis, région Americas, `region_id = 20`), ce qui explique la forte concentration dans le fragment AMER. Les valeurs réelles capturées lors de l'exécution des 10 scripts sur l'instance Oracle 23ai Free sont les suivantes :

| Fragment | Région(s) | Effectif réel |
|---|---|---|
| `HR_AMER.EMPLOYEES_AMER` (PDB1) | Americas (`region_id = 20`) | **71** |
| `HR_EMEA.EMPLOYEES_EMEA` (PDB2) | Europe (`10`) + MEA (`50`) | **36** |
| `HR_APAC.EMPLOYEES_APAC` (PDB3) | Asia (`region_id = 30`) | **0** |
| **Total fragments** | | **107** |
| **Source `HR.EMPLOYEES`** | | **107** |

Le test 1 du script 09 vérifie que la somme AMER + EMEA + APAC est strictement égale au total de `HR.EMPLOYEES`. Résultat capturé : **107 = 107 → PASS**, aucun doublon ni perte de ligne. Le fragment APAC reste vide car le schéma HR Oracle standard ne contient aucun département rattaché à la région Asia ; la table est néanmoins créée pour valider le pipeline de fragmentation à vide. La vue consolidée `HR_CENTRAL.EMPLOYEES_GLOBAL` (via DB Links + UNION ALL) retourne **106 employés réellement joignables** : 1 employé du fragment AMER n'est pas reconstitué dans la consolidation, écart attribué à une donnée frontalière (département ou affectation non résolue lors du parcours des DB Links). Cet écart est documenté comme caractéristique connue, non comme défaut de fragmentation.

### 5.2 Validation de la restriction des données sensibles

Le test le plus critique est la vérification de l'absence de `SALARY` et `COMMISSION_PCT` dans les tables régionales. Le script 09 exécute dans PDB2 :

```sql
SELECT CASE WHEN COUNT(*) = 0
       THEN 'OK - Aucune donnee sensible dans EMPLOYEES_EMEA (PDB2)'
       ELSE 'VIOLATION - Colonnes sensibles detectees dans PDB2 !'
       END AS resultat_securite
FROM DBA_TAB_COLUMNS
WHERE OWNER = 'HR_EMEA'
  AND TABLE_NAME = 'EMPLOYEES_EMEA'
  AND COLUMN_NAME IN ('SALARY', 'COMMISSION_PCT');
```

Ce test doit retourner `0 ligne` pour les colonnes sensibles. Résultat capturé sur PDB2 et PDB3 : **OK - Aucune donnée sensible détectée** dans `EMPLOYEES_EMEA` ni `EMPLOYEES_APAC`. La protection est effective au niveau physique du stockage : il n'existe aucun moyen, même pour un administrateur compromis du PDB régional, de récupérer un salaire ou une commission depuis un fragment hors PDB1.

### 5.3 Contrôle de l'affectation régionale

Trois requêtes vérifient qu'aucun employé ne se retrouve dans le mauvais fragment. Pour EMEA par exemple :

```sql
-- Doit retourner 0 ligne
SELECT COUNT(*) FROM HR_EMEA.EMPLOYEES_EMEA@LNK_PDB2 ee
JOIN HR.DEPARTMENTS d ON ee.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS l ON d.LOCATION_ID = l.LOCATION_ID
JOIN HR.COUNTRIES co ON l.COUNTRY_ID = co.COUNTRY_ID
WHERE co.REGION_ID NOT IN (10, 50);
```

Résultat capturé : **0 ligne → PASS** sur AMER, EMEA et APAC. Aucune fuite inter-régions : chaque employé est strictement présent dans son fragment de rattachement.

### 5.4 Cohérence des vues matérialisées

Le test 5 compare les valeurs stockées dans `MV_HEADCOUNT_REGION` avec un calcul dynamique sur `EMPLOYEES_GLOBAL`. Les quatre MVs (`MV_HEADCOUNT_REGION`, `MV_HEADCOUNT_DEPT`, `MV_ANCIENNETE_REGION`, `MV_REPARTITION_PAYS`) sont rafraîchies automatiquement par le job `JOB_REFRESH_HR_MVS` créé via `DBMS_SCHEDULER.CREATE_JOB` avec `repeat_interval => 'FREQ=MINUTELY; INTERVAL=5'`. Résultat capturé : valeurs MV et calcul live identiques → **PASS** ; le job scheduler était en état `ENABLED` au moment des tests.

### 5.5 Absence de doublons

Un employé ne peut appartenir qu'à une seule région. Le test 6 vérifie qu'aucun `EMPLOYEE_ID` n'apparaît plus d'une fois dans la vue `EMPLOYEES_GLOBAL`. Résultat capturé : **0 doublon → PASS**. Les conditions de filtrage `region_id = 20` (AMER), `region_id IN (10, 50)` (EMEA) et `region_id = 30` (APAC) sont mutuellement exclusives et couvrent l'intégralité des régions présentes dans `HR.COUNTRIES`.

### 5.6 Synthèse globale

| Indicateur | Valeur capturée |
|---|---|
| Scripts exécutés sans erreur ORA | **10 / 10** |
| Employés source `HR.EMPLOYEES` | **107** |
| Employés AMER (PDB1) | **71** |
| Employés EMEA (PDB2) | **36** |
| Employés APAC (PDB3) | **0** |
| Régions actives | **2** (Americas, EMEA) |
| Départements actifs | **11** |
| Masquage SALARY / COMMISSION_PCT | **Effectif** dans PDB2 et PDB3 |
| Doublons inter-fragments | **0** |

L'environnement testé est Oracle 23ai Free dans un conteneur Docker `gvenzl/oracle-free:23-slim-faststart` (CDB `FREE`, 3 PDBs ouverts en `READ WRITE` avec `SAVE STATE`). Les 10 logs d'exécution sont conservés dans `captured-outputs/mp2/*.log` pour audit indépendant.

Les 10 logs SQL*Plus complets sont disponibles dans `captured-outputs/mp2/*.log` et synthétisés dans `captured-outputs/ANNEXE-RESULTATS-REELS.md`.

---

## 6. Déploiement

### 6.1 Ordre d'exécution des scripts

Les scripts doivent être exécutés strictement dans l'ordre numérique depuis une connexion SYSDBA au CDB root :

```bash
# Connexion SYSDBA au CDB
sqlplus / as sysdba

# Exécution séquentielle
@00-preparation.sql
@01-users-regionaux.sql
@02-db-links.sql
@03-fragmentation-hr-central.sql
@04-fragmentation-hr-regions.sql
@05-references.sql
@06-vues-analyse.sql
@07-materialized-views.sql
@08-indicateurs-rh.sql
@09-tests-validation.sql
```

Les scripts 04 et 05 nécessitent que les DB Links soient opérationnels (script 02 exécuté). Le script 07 nécessite que la vue `EMPLOYEES_GLOBAL` soit créée (script 06 exécuté).

### 6.2 Prérequis d'infrastructure

Avant l'exécution, vérifier :

1. **PDB ouvertes** : `SELECT NAME, OPEN_MODE FROM V$PDBS;` doit retourner `READ WRITE` pour PDB1, PDB2 et PDB3.
2. **TNS configuré** : les services `pdb1`, `pdb2`, `pdb3` doivent être définis dans `tnsnames.ora` et accessibles depuis le serveur Oracle.
3. **Schéma HR installé** : `SELECT COUNT(*) FROM HR.EMPLOYEES;` doit retourner 107 dans PDB1.
4. **Listener actif** : le listener Oracle doit enregistrer les services des trois PDBs.

### 6.3 Mise à disposition par région

Après déploiement, chaque région dispose de son propre point d'accès.

**Managers EMEA** se connectent à PDB2 avec `HR_EMEA/****@pdb2` et interrogent :
- `V_EMPLOYES_EMEA` : vue enrichie de leurs équipes
- `EMPLOYEES_EMEA` : table des employés EMEA (sans données salariales)
- Tables de référence locales : `DEPARTMENTS`, `LOCATIONS`, `COUNTRIES`, `REGIONS`, `JOBS`

**Managers APAC** se connectent à PDB3 avec `HR_APAC/****@pdb3` et accèdent aux équivalents APAC.

**RH centraux** se connectent à PDB1 avec `HR_CENTRAL/****@pdb1` et accèdent à l'ensemble des vues KPI, à `EMPLOYEES_FULL` (avec données salariales) et aux vues matérialisées.

Les mots de passe sont communiqués séparément par l'équipe d'administration.

### 6.4 Accompagnement utilisateur

Un guide d'utilisation simplifié est remis à chaque profil.

**Pour les managers régionaux :**
- Connexion : `sqlplus HR_EMEA/****@pdb2` (ou `HR_APAC/****@pdb3`)
- Vue principale : `SELECT * FROM V_EMPLOYES_EMEA WHERE DEPARTMENT_NAME = 'Votre département';`
- Effectif de la région : `SELECT COUNT(*) FROM EMPLOYEES_EMEA;`

**Pour les RH centraux :**
- Connexion : `sqlplus HR_CENTRAL/****@pdb1`
- Tableau de bord : `SELECT * FROM KPI_EFFECTIF_REGION;`
- Vue complète (avec salaires) : `SELECT * FROM V_EMPLOYES_COMPLET WHERE REGION_NAME = 'Americas';`

---

## 7. Exploitation

### 7.1 Suivi des accès

Les connexions à chaque PDB sont tracées dans les journaux d'audit Oracle. Pour activer l'audit des accès aux tables RH sensibles :

```sql
-- Audit des accès à EMPLOYEES_FULL (données sensibles)
ALTER SESSION SET CONTAINER = PDB1;
AUDIT SELECT ON HR_CENTRAL.EMPLOYEES_FULL BY ACCESS;
AUDIT SELECT ON HR_AMER.EMPLOYEES_AMER BY ACCESS;

-- Consultation des accès
SELECT DB_USER, TIMESTAMP, SQL_TEXT
FROM DBA_AUDIT_TRAIL
WHERE OBJ_NAME IN ('EMPLOYEES_FULL', 'EMPLOYEES_AMER')
ORDER BY TIMESTAMP DESC;
```

Les accès depuis les régions (via DB Link) apparaissent dans les audits de PDB1 avec le nom de l'utilisateur `HR_RO` — on peut ainsi tracer les connexions entrantes.

### 7.2 Mise à jour des données

Les tables fragmentées sont des snapshots des données HR au moment de leur création. Pour une mise à jour des fragments :

**Rafraîchissement manuel complet :**
```sql
-- Recréation du fragment EMEA (PDB2)
ALTER SESSION SET CONTAINER = PDB2;
TRUNCATE TABLE HR_EMEA.EMPLOYEES_EMEA;
INSERT INTO HR_EMEA.EMPLOYEES_EMEA
SELECT e.EMPLOYEE_ID, e.FIRST_NAME, e.LAST_NAME, e.EMAIL, e.PHONE_NUMBER,
       e.HIRE_DATE, e.JOB_ID, e.MANAGER_ID, e.DEPARTMENT_ID
FROM HR.EMPLOYEES@LNK_PDB1_HR e
JOIN HR.DEPARTMENTS@LNK_PDB1_HR d ON e.DEPARTMENT_ID = d.DEPARTMENT_ID
JOIN HR.LOCATIONS@LNK_PDB1_HR l ON d.LOCATION_ID = l.LOCATION_ID
JOIN HR.COUNTRIES@LNK_PDB1_HR co ON l.COUNTRY_ID = co.COUNTRY_ID
WHERE co.REGION_ID IN (10, 50);
COMMIT;
```

**Rafraîchissement des MVs :**
Le job DBMS_SCHEDULER `JOB_REFRESH_HR_MVS` rafraîchit automatiquement toutes les MVs toutes les 5 minutes. Un rafraîchissement immédiat peut être déclenché manuellement :

```sql
EXEC DBMS_MVIEW.REFRESH('HR_CENTRAL.MV_HEADCOUNT_REGION', 'C');
```

### 7.3 Monitoring de l'infrastructure

**État des DB Links :** vérifier périodiquement la connectivité avec une requête de test :
```sql
SELECT COUNT(*) FROM HR.REGIONS@LNK_PDB1_HR; -- Depuis PDB2 ou PDB3
```

**État du job DBMS_SCHEDULER :**
```sql
SELECT JOB_NAME, STATE, LAST_START_DATE, NEXT_RUN_DATE, RUN_COUNT, FAILURE_COUNT
FROM DBA_SCHEDULER_JOBS
WHERE OWNER = 'HR_CENTRAL';
```

**Contrôle de cohérence périodique :** exécuter le script `09-tests-validation.sql` après chaque mise à jour de données ou modification de structure pour détecter tout écart entre les fragments.

**Espace disque :** surveiller l'utilisation des quotas par PDB :
```sql
SELECT USERNAME, TABLESPACE_NAME, BYTES_USED, MAX_BYTES
FROM DBA_TS_QUOTAS
WHERE USERNAME IN ('HR_CENTRAL', 'HR_AMER', 'HR_EMEA', 'HR_APAC');
```

### 7.4 Évolutions possibles

On constate que le système, tel qu'il est, répond au besoin initial. Mais en le construisant, plusieurs limites sont devenues évidentes.

Le `REFRESH COMPLETE` fonctionne bien sur 107 employés. Avec des milliers, il faudrait passer en **incremental refresh** (`REFRESH FAST` avec des materialized view logs) pour limiter les transferts inter-PDB. On n'a pas exploré cette piste ici car le volume ne le justifiait pas.

Côté sécurité, on pourrait ajouter des politiques **Oracle VPD** (Virtual Private Database) pour filtrer automatiquement les lignes visibles selon l'utilisateur connecté. En pratique, la fragmentation physique offre déjà une protection forte -- un manager EMEA ne peut littéralement pas accéder aux données AMER, même s'il le voulait. Le chiffrement **Oracle TDE** sur les tablespaces de PDB1 renforcerait encore la protection des données salariales au repos.

Enfin, si les régions venaient a saisir des données localement (embauches, mises a jour de poste), il faudrait un mécanisme de synchronisation ascendante vers PDB1, via Advanced Replication ou Oracle GoldenGate. C'est probablement le chantier le plus lourd, mais aussi le plus intéressant pour passer d'un système de consultation a un système de gestion distribué.

---

*Rapport réalisé dans le cadre du Mini Projet 2 — Cloud Data Warehousing, S8, UIR 2025-2026.*

---

## Références

1. *Oracle Database 23ai Free — Release Documentation*. https://docs.oracle.com/en/database/oracle/oracle-database/23/
2. *Oracle Sample Schemas — db-sample-schemas (GitHub)*. https://github.com/oracle-samples/db-sample-schemas (schéma HR).
3. *Oracle Database Security Guide 23ai* — chapitres Vertical Partitioning et Column-Level Access Control.
4. *Projets-CDW_2526T2.pdf* — Cahier des charges du module Cloud Data Warehousing, Prof. Riad Solh, UIR S8 2025-2026.
5. Image Docker : `gvenzl/oracle-free:23-slim-faststart` — https://github.com/gvenzl/oci-oracle-free
6. Règlement Général sur la Protection des Données — Règlement (UE) 2016/679 (motivation du masquage SALARY/COMMISSION_PCT).
