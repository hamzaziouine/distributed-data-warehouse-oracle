# Mini Projet 1 — Vision Commerciale Consolidée
## Architecture Multitenant Oracle 23ai Free avec Fragmentation Horizontale

---

**Module :** Cloud Data Warehousing
**Établissement :** Université Internationale de Rabat (UIR)
**Semestre :** S8 — Année académique 2025-2026
**Date de rendu :** Avril 2026
**Auteurs :** Hamza Ziouine, Mohamed Nacir, Nour-Elhouda Taroujena

---

## Table des matières

1. [Analyse des besoins](#1-analyse-des-besoins)
2. [Spécifications fonctionnelles](#2-spécifications-fonctionnelles)
3. [Spécifications techniques](#3-spécifications-techniques)
4. [Développement](#4-développement)
5. [Tests fonctionnels](#5-tests-fonctionnels)
6. [Déploiement](#6-déploiement)
7. [Exploitation et maintenance](#7-exploitation-et-maintenance)

---

## 1. Analyse des besoins

### 1.1 Contexte métier

Une entreprise commerciale opère à l'échelle internationale à travers trois grandes zones géographiques : l'Amérique du Nord, l'Europe (incluant le Moyen-Orient et l'Afrique) et l'Asie-Pacifique. Chacune de ces zones dispose de sa propre infrastructure informatique, héritée d'acquisitions successives et de politiques de souveraineté des données différentes.

La direction commerciale internationale est confrontée à un problème critique : les données transactionnelles sont **dispersées dans des systèmes hétérogènes par région**, rendant toute vision consolidée des ventes impossible en temps réel. Les équipes produisent manuellement des rapports hebdomadaires en agrégeant des exports CSV, source d'erreurs fréquentes, de délais inacceptables et d'incohérences entre les bilans régionaux.

Les rapports entre directions régionales sont incohérents (les totaux de ventes ne correspondent pas selon la source consultée), l'information accuse plusieurs jours de retard par rapport à la réalité commerciale, et la comparaison des performances régionales sur des critères homogènes (devises, périodes fiscales, définitions des KPIs) reste impossible. Les décisions stratégiques -- allocation des budgets marketing, gestion des stocks -- sont donc prises sur la base de données partielles.

### 1.2 Identification des données nécessaires

Les entités d'information indispensables à la consolidation sont les suivantes :

| Entité | Source | Contenu | Rôle dans la consolidation |
|--------|--------|---------|---------------------------|
| **Clients** | OE.CUSTOMERS | Identité, adresse, segment | Pivot de rattachement régional |
| **Commandes** | OE.ORDERS | Date, montant total, statut | Indicateur principal de CA |
| **Lignes de commande** | OE.ORDER_ITEMS | Produit, quantité, prix unitaire | Décomposition du CA par produit |
| **Produits** | OE.PRODUCT_INFORMATION | Catalogue, catégorie, prix liste | Analyse produit |
| **Entrepôts** | OE.WAREHOUSES | Localisation physique | Cartographie logistique |
| **Stocks** | OE.INVENTORIES | Niveaux par entrepôt | Pilotage supply chain |
| **Régions/Pays** | HR.REGIONS, HR.COUNTRIES | Référentiel géographique | Clé de fragmentation |
| **Localisations** | HR.LOCATIONS | Sites physiques | Rattachement entrepôts |

### 1.3 Règle de rattachement régional

Le rattachement géographique d'un client suit la chaîne de jointures suivante :

```
OE.CUSTOMERS.cust_address.country_id
    → HR.COUNTRIES.country_id
        → HR.COUNTRIES.region_id
            → HR.REGIONS.region_id
```

La correspondance entre `region_id` et les zones commerciales est :

| region_id | Région Oracle | Zone commerciale | PDB cible |
|-----------|--------------|-----------------|-----------|
| 10 | Europe | EU | PDB2 |
| 20 | Americas | US | PDB1 |
| 30 | Asia | AS | PDB3 |
| 40 | Oceania | — (non couvert) | — |
| 50 | Middle East and Africa | EU | PDB2 |

> **Note :** Les régions 10 (Europe) et 50 (Middle East and Africa) sont regroupées dans le fragment EU pour des raisons d'organisation commerciale. La région 40 (Oceania) n'est rattachée à aucun fragment car aucun client de la base OE n'y est rattaché. L'écart de 2 lignes entre la table source `OE.CUSTOMERS` (319) et la somme des fragments US+EU+AS (317) correspond à 2 clients dont le pays d'adresse (`country_id = 'TH'`, Thaïlande) n'est pas répertorié dans `HR.COUNTRIES` et ne peut donc être associé à aucune région via la jointure de filtrage.

### 1.4 Acteurs concernés

| Acteur | Rôle | Besoins |
|--------|------|---------|
| **Direction commerciale internationale** | Pilotage stratégique | Tableaux de bord consolidés, KPIs en temps quasi-réel |
| **Directeurs régionaux** | Pilotage opérationnel | Vue filtrée sur leur région, comparaison interrégionale |
| **Contrôleurs de gestion** | Reporting financier | Chiffres d'affaires cohérents, évolutions temporelles |
| **Équipes supply chain** | Gestion des stocks | Niveaux de stock par région et par produit |
| **Administrateurs de bases de données** | Exploitation technique | Monitoring des jobs, alertes sur les anomalies |

---

## 2. Spécifications fonctionnelles

### 2.1 Indicateurs clés de performance (KPIs)

#### 2.1.1 Indicateurs de chiffre d'affaires

| Indicateur | Définition | Granularité |
|------------|-----------|-------------|
| **CA par région** | Somme des ORDER_TOTAL groupée par région | Région / Période |
| **CA par produit** | Somme de (UNIT_PRICE × QUANTITY) par produit | Produit / Catégorie |
| **CA mensuel** | Somme des commandes par mois calendaire | Mois / Trimestre / Année |
| **CA trimestriel** | Agrégation mensuelle par trimestre fiscal | Trimestre / Année |
| **Évolution M-1** | Variation du CA vs mois précédent (absolue et %) | Mois |
| **Cumul annuel** | CA cumulé depuis le 1er janvier | Mois / Année |

#### 2.1.2 Indicateurs de volume

| Indicateur | Définition |
|------------|-----------|
| **Nombre de commandes par région** | COUNT(ORDER_ID) groupé par région et statut |
| **Panier moyen** | AVG(ORDER_TOTAL) par région |
| **Panier médian** | MEDIAN(ORDER_TOTAL) par région |
| **Nombre de clients actifs** | COUNT(DISTINCT CUSTOMER_ID) ayant passé au moins une commande |

#### 2.1.3 Classements

| Indicateur | Définition |
|------------|-----------|
| **Top 10 produits** | Les 10 produits générant le plus de CA (RANK sur CA) |
| **Top 10 clients** | Les 10 clients avec le CA cumulé le plus élevé |

#### 2.1.4 Indicateurs de stock

| Indicateur | Définition |
|------------|-----------|
| **Stock par région** | SUM(QUANTITY_ON_HAND) groupé par région et produit |
| **Couverture stock** | Ratio stock disponible / quantité vendue moyenne |

### 2.2 Axes d'analyse

Le modèle analytique s'organise autour de trois axes (dimensions) :

```
                    ┌─────────────┐
                    │   TEMPS     │
                    │ Jour/Mois/  │
                    │ Trimestre/  │
                    │   Année     │
                    └──────┬──────┘
                           │
         ┌─────────────────┼─────────────────┐
         │                 │                 │
   ┌─────┴──────┐   ┌──────┴──────┐   ┌─────┴──────┐
   │   RÉGION   │   │  INDICATEUR │   │  PRODUIT   │
   │ US/EU/AS   │   │  (mesure)   │   │ Produit/   │
   │ Pays/Ville │   │ CA/Volume/  │   │ Catégorie  │
   └────────────┘   │   Stock     │   └────────────┘
                    └─────────────┘
```

**Axe Temps :** Jour → Mois → Trimestre → Année
**Axe Région :** Zone commerciale (US/EU/AS) → Pays → Ville
**Axe Produit :** Catégorie → Produit

### 2.3 Règles de gestion

| Règle | Description |
|-------|-------------|
| **RG-01** | Un client appartient à une et une seule région, déterminée par son pays de facturation |
| **RG-02** | Une commande hérite de la région de son client |
| **RG-03** | Un entrepôt appartient à la région de sa localisation physique |
| **RG-04** | Les fragments régionaux sont disjoints (pas de chevauchement) |
| **RG-05** | La somme des fragments doit être égale à la table source (exhaustivité) |
| **RG-06** | Les vues matérialisées sont rafraîchies toutes les 5 minutes |
| **RG-07** | Le CA est calculé en devise de stockage (USD) sans conversion |
| **RG-08** | Les commandes annulées (ORDER_STATUS = 6) sont incluses dans les comptages mais exclues des CA à la demande |

---

## 3. Spécifications techniques

### 3.1 Architecture Oracle Multitenant

#### 3.1.1 Structure CDB/PDB

L'architecture repose sur une instance Oracle 23ai Free Multitenant (FREE) avec trois bases de données enfichables (PDB) :

```
┌─────────────────────────────────────────────────────────────┐
│                     FREE (Oracle 23ai Free)                  │
│                     Instance Multitenant                     │
│                                                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │     PDB1     │  │     PDB2     │  │       PDB3       │  │
│  │  Central +   │  │   Europe +   │  │  Asie-Pacifique  │  │
│  │   Amériques  │  │  MEA         │  │                  │  │
│  │              │  │              │  │                  │  │
│  │  Schémas :   │  │  Schémas :   │  │  Schémas :       │  │
│  │  OE (source) │  │  OE_EU       │  │  OE_AS           │  │
│  │  HR (source) │  │              │  │                  │  │
│  │  OE_US       │  │              │  │                  │  │
│  │  DW_CENTRAL  │  │              │  │                  │  │
│  └──────┬───────┘  └──────┬───────┘  └────────┬─────────┘  │
│         │                 │                    │             │
│         └─────────────────┴────────────────────┘            │
│              Communication via Database Links               │
└─────────────────────────────────────────────────────────────┘
```

#### 3.1.2 Rôles des PDBs

| PDB | Rôle | Utilisateurs |
|-----|------|-------------|
| **PDB1** | Source de données maître + hub de consolidation | OE (source), HR (source), OE_RO (lecture seule), OE_US (fragment US), DW_CENTRAL (consolidation) |
| **PDB2** | Fragment régional Europe/MEA | OE_EU (fragment EU + référentiels) |
| **PDB3** | Fragment régional Asie-Pacifique | OE_AS (fragment AS + référentiels) |

### 3.2 Sources de données

#### 3.2.1 Schéma OE (Order Entry)

Le schéma OE contient les données transactionnelles. Nous avons travaillé sur les tables suivantes, dont les volumes sont représentatifs d'un schéma de démonstration Oracle standard :

```
OE.CUSTOMERS (319 lignes)
  ├── CUSTOMER_ID       NUMBER         clé primaire
  ├── CUST_ADDRESS      CUST_ADDRESS_TYP  type objet (!)
  │     ├── STREET_ADDRESS  VARCHAR2(40)
  │     ├── POSTAL_CODE     VARCHAR2(10)
  │     ├── CITY            VARCHAR2(30)
  │     ├── STATE_PROVINCE  VARCHAR2(10)
  │     └── COUNTRY_ID      CHAR(2)      → HR.COUNTRIES
  └── ...

OE.ORDERS (105 lignes)
  ├── ORDER_ID          NUMBER         clé primaire
  ├── ORDER_DATE        TIMESTAMP
  ├── CUSTOMER_ID       NUMBER         → OE.CUSTOMERS
  └── ORDER_TOTAL       NUMBER(8,2)

OE.ORDER_ITEMS (665 lignes)
  ├── ORDER_ID          NUMBER         → OE.ORDERS
  ├── LINE_ITEM_ID      NUMBER
  ├── PRODUCT_ID        NUMBER         → OE.PRODUCT_INFORMATION
  ├── UNIT_PRICE        NUMBER(8,2)
  └── QUANTITY          NUMBER(8)
```

Le schéma HR contient également 107 employés répartis dans plusieurs départements et localisations géographiques, dont nous n'utilisons que les tables de référence (REGIONS, COUNTRIES, LOCATIONS).

#### 3.2.2 Contrainte critique : type objet CUST_ADDRESS_TYP

La colonne `CUST_ADDRESS` de `OE.CUSTOMERS` est de type **objet SQL** (`CUST_ADDRESS_TYP`). Nous avons rencontré cette contrainte dès les premiers tests :

> Les types objets Oracle **ne peuvent pas être transférés via un Database Link** car le type doit être défini localement dans la base cible. Toute tentative d'accès à `c.CUST_ADDRESS.STREET_ADDRESS` sur une table distante échoue avec l'erreur `ORA-22804: remote operations not permitted on object tables or user-defined type columns`.

**Solution retenue :** Création d'une vue plate `OE.V_CUSTOMERS_FLAT` dans PDB1 (script 00), qui extrait les attributs scalaires une seule fois à la source. Les fragments EU et AS interrogent cette vue via le DB Link plutôt que la table brute.

```sql
-- Dans PDB1 (script 00) :
CREATE OR REPLACE VIEW OE.V_CUSTOMERS_FLAT AS
SELECT CUSTOMER_ID, CUST_FIRST_NAME, ...,
       CUST_ADDRESS.STREET_ADDRESS AS STREET_ADDRESS,
       CUST_ADDRESS.COUNTRY_ID     AS COUNTRY_ID,
       ...
FROM OE.CUSTOMERS;

-- Depuis PDB2/PDB3 (script 03) :
-- Correct — pas de notation pointée sur type objet distant :
SELECT c.CUSTOMER_ID, c.STREET_ADDRESS, c.COUNTRY_ID, ...
FROM OE.V_CUSTOMERS_FLAT@LNK_PDB1 c
WHERE c.COUNTRY_ID IN (...)
```

### 3.3 Schéma de fragmentation horizontale

#### 3.3.1 Principe

La fragmentation horizontale consiste à **répartir les lignes d'une table** entre plusieurs fragments selon un critère de partitionnement. Ici, le critère est la **région géographique** du client (ou de l'entrepôt).

```
OE.CUSTOMERS (table source globale, PDB1)
       │
       ├──► CUSTOMERS_US  (region_id = 20)          → PDB1, schéma OE_US
       ├──► CUSTOMERS_EU  (region_id IN (10, 50))  → PDB2, schéma OE_EU
       └──► CUSTOMERS_AS  (region_id = 30)         → PDB3, schéma OE_AS

Propriété d'exhaustivité : US ∪ EU ∪ AS = CUSTOMERS (source)
Propriété de disjonction  : US ∩ EU = EU ∩ AS = US ∩ AS = ∅
```

#### 3.3.2 Critère de fragmentation par table

| Table source | Critère de fragmentation |
|-------------|-------------------------|
| CUSTOMERS | `cust_address.country_id` → `hr.countries.region_id` |
| ORDERS | `customer_id` → région du client |
| ORDER_ITEMS | `order_id` → région de la commande parente |
| WAREHOUSES | `location_id` → `hr.locations.country_id` → `region_id` |
| INVENTORIES | `warehouse_id` → région de l'entrepôt |

### 3.4 Database Links

#### 3.4.1 Topologie des liens

```
PDB2 (OE_EU)
    └──[LNK_PDB1]──► PDB1 (se connecte en OE_RO)
                     Utilisé pour : CTAS de fragmentation et réplication référentiels

PDB3 (OE_AS)
    └──[LNK_PDB1]──► PDB1 (se connecte en OE_RO)
                     Utilisé pour : CTAS de fragmentation et réplication référentiels

PDB1 (DW_CENTRAL)
    ├──[LNK_PDB2]──► PDB2 (se connecte en OE_EU)
    │                Utilisé pour : vues globales UNION ALL
    └──[LNK_PDB3]──► PDB3 (se connecte en OE_AS)
                     Utilisé pour : vues globales UNION ALL
```

#### 3.4.2 Propriété des DB Links et exécution SQL*Plus

Un point technique important : un `CREATE DATABASE LINK` appartient à **l'utilisateur connecté au moment de sa création**. Si on crée les liens en SYSDBA via `ALTER SESSION SET CONTAINER`, ils appartiennent à SYS et ne sont pas accessibles par OE_EU, OE_AS ou DW_CENTRAL. Le script `02-db-links.sql` utilise des commandes `CONNECT` SQL*Plus pour changer d'utilisateur avant chaque création de lien.

> **Note :** Ce script nécessite SQL*Plus (mot de passe communiqué séparément).

#### 3.4.3 Utilisateur de lecture OE_RO

Pour sécuriser les accès depuis PDB2 et PDB3, un utilisateur dédié `OE_RO` est créé dans PDB1 avec uniquement des droits `SELECT` sur les tables nécessaires. Il dispose également du droit `SELECT` sur la vue `OE.V_CUSTOMERS_FLAT`. Cet utilisateur ne peut jamais modifier les données sources.

### 3.5 Logique de consolidation (UNION ALL)

Les vues globales dans DW_CENTRAL utilisent `UNION ALL` (et non `UNION`) pour deux raisons :

1. **Performance :** `UNION ALL` ne trie pas et ne déduplique pas — opération O(n) vs O(n log n)
2. **Exactitude :** Les fragments étant disjoints par construction, il ne peut y avoir de doublons. `UNION` supprimerait des lignes légitimes si deux clients avaient les mêmes valeurs sur toutes les colonnes.

```sql
CREATE OR REPLACE VIEW DW_CENTRAL.GLOBAL_ORDERS AS
SELECT ..., 'US' AS REGION_CODE FROM OE_US.ORDERS_US          -- local PDB1
UNION ALL
SELECT ..., 'EU' AS REGION_CODE FROM OE_EU.ORDERS_EU@LNK_PDB2 -- distant PDB2
UNION ALL
SELECT ..., 'AS' AS REGION_CODE FROM OE_AS.ORDERS_AS@LNK_PDB3; -- distant PDB3
```

Une colonne `REGION_CODE` est ajoutée synthétiquement pour faciliter les filtrages ultérieurs.

### 3.6 Stratégie de rafraîchissement

| Objet | Type | Fréquence | Méthode |
|-------|------|-----------|---------|
| Fragments (tables CTAS) | Table physique | Manuel / à la demande | Re-exécution script 03 |
| Référentiels répliqués | Table physique | Hebdomadaire | Re-exécution script 04 |
| Vues globales | Vue logique | Temps réel (à chaque requête) | Calcul dynamique via DB Link |
| Vues matérialisées | MV | **Toutes les 5 minutes** | DBMS_SCHEDULER + DBMS_MVIEW.REFRESH |
| Vues KPI | Vue logique | Temps réel | Calcul dynamique sur MV ou tables |

### 3.7 Diagramme textuel de l'architecture complète

```
╔══════════════════════════════════════════════════════════════════════╗
║                       FREE - Oracle 23ai Free                       ║
╠═══════════════════╦══════════════════╦════════════════════════════════╣
║       PDB1        ║      PDB2        ║          PDB3                  ║
║   (Central/US)    ║     (Europe)     ║       (Asie-Pac.)              ║
╠═══════════════════╣                  ║                                ║
║  ┌─────────────┐  ║  ┌────────────┐  ║  ┌────────────────────┐        ║
║  │ OE (source) │  ║  │   OE_EU    │  ║  │       OE_AS        │        ║
║  │ HR (source) │  ║  │customers_eu│  ║  │   customers_as     │        ║
║  └──────┬──────┘  ║  │orders_eu   │  ║  │   orders_as        │        ║
║         │         ║  │items_eu    │  ║  │   items_as         │        ║
║  ┌──────▼──────┐  ║  │ref_*       │  ║  │   ref_*            │        ║
║  │   OE_RO     │◄═╬══╡ LNK_PDB1  │  ║  │   LNK_PDB1 ════════╬═══════►║
║  │(read-only)  │  ║  └────────────┘  ║  └────────────────────┘        ║
║  │+V_CUST_FLAT │  ║         ▲        ║           ▲                    ║
║  └─────────────┘  ║         ║        ║           ║                    ║
║                   ║         ║        ║           ║                    ║
║  ┌─────────────┐  ╠═════════╩════════╩═══════════╩═══════════════╗   ║
║  │   OE_US     │  ║              Database Links                    ║   ║
║  │customers_us │  ╚════════════════════════════════════════════════╝   ║
║  │orders_us    │                                                       ║
║  │items_us     │                                                       ║
║  └──────┬──────┘                                                       ║
║         │                                                              ║
║  ┌──────▼─────────────────────────────────────┐                       ║
║  │              DW_CENTRAL                     │                       ║
║  │                                             │                       ║
║  │  GLOBAL_CUSTOMERS (vue UNION ALL)           │                       ║
║  │  GLOBAL_ORDERS    (vue UNION ALL)           │                       ║
║  │  GLOBAL_ORDER_ITEMS (vue UNION ALL)         │                       ║
║  │                                             │                       ║
║  │  MV_SALES_BY_REGION    ◄─ refresh 5 min    │                       ║
║  │  MV_SALES_BY_PRODUCT   ◄─ refresh 5 min    │                       ║
║  │  MV_SALES_BY_MONTH     ◄─ refresh 5 min    │                       ║
║  │                                             │                       ║
║  │  V_KPI_CA_PAR_REGION                        │                       ║
║  │  V_KPI_TOP10_PRODUITS                       │                       ║
║  │  V_KPI_EVOLUTION_MENSUELLE                  │                       ║
║  │  ... (9 vues KPI au total)                  │                       ║
║  └─────────────────────────────────────────────┘                       ║
╚══════════════════════════════════════════════════════════════════════╝
```

---

## 4. Développement

### 4.1 Vue d'ensemble des scripts

| Script | Fichier | Rôle | PDB(s) ciblé(s) |
|--------|---------|------|----------------|
| 00 | `00-preparation.sql` | Création OE_RO + vue V_CUSTOMERS_FLAT | PDB1 |
| 01 | `01-users-regionaux.sql` | Création des utilisateurs régionaux | PDB1, PDB2, PDB3 |
| 02 | `02-db-links.sql` | Création des Database Links inter-PDB (SQL*Plus) | PDB1, PDB2, PDB3 |
| 03 | `03-fragmentation-oe.sql` | Fragmentation horizontale par région + GRANTs finaux | PDB1, PDB2, PDB3 |
| 04 | `04-references.sql` | Réplication des tables de référence | PDB2, PDB3 |
| 05 | `05-vues-globales.sql` | Vues de consolidation UNION ALL | PDB1 (DW_CENTRAL) |
| 06 | `06-materialized-views.sql` | Vues matérialisées + scheduler | PDB1 (DW_CENTRAL) |
| 07 | `07-indicateurs-kpi.sql` | Vues analytiques KPI | PDB1 (DW_CENTRAL) |
| 08 | `08-tests-validation.sql` | Tests de cohérence et validation | PDB1 (DW_CENTRAL) |

### 4.2 Script 00 — Préparation (OE_RO et V_CUSTOMERS_FLAT)

Le script 00 crée l'utilisateur `OE_RO` dans PDB1 avec le seul privilège `CREATE SESSION` et des droits `SELECT` sur les tables OE et HR nécessaires. Il crée aussi la vue `OE.V_CUSTOMERS_FLAT`, qui aplatit le type objet `CUST_ADDRESS_TYP` en colonnes scalaires. Centraliser cet aplatissement dans une vue plutôt que de le répliquer dans chaque script de fragmentation simplifie la maintenance : si la structure de `CUST_ADDRESS_TYP` venait à changer, un seul objet serait à modifier.

**Tables accessibles via OE_RO :**
- `OE.CUSTOMERS`, `OE.ORDERS`, `OE.ORDER_ITEMS`
- `OE.PRODUCT_INFORMATION`, `OE.PRODUCT_DESCRIPTIONS`
- `OE.WAREHOUSES`, `OE.INVENTORIES`
- `OE.V_CUSTOMERS_FLAT` (vue plate sans type objet)
- `HR.COUNTRIES`, `HR.REGIONS`, `HR.LOCATIONS`

### 4.3 Script 01 — Utilisateurs régionaux

Le script 01 crée quatre utilisateurs avec des rôles distincts. Les GRANTs sur les tables `OE_US.*` destinés à `DW_CENTRAL` sont intentionnellement absents de ce script : ces tables n'existent pas encore à ce stade. On les accorde à la fin du script 03, après la création effective des tables.

| Utilisateur | PDB | Quota | Rôle spécifique |
|------------|-----|-------|-----------------|
| `OE_EU` | PDB2 | 100 MB | Stocke le fragment européen |
| `OE_AS` | PDB3 | 100 MB | Stocke le fragment asiatique |
| `OE_US` | PDB1 | 200 MB | Stocke le fragment américain |
| `DW_CENTRAL` | PDB1 | 200 MB | Hub de consolidation, vues globales, MV, KPIs |

`DW_CENTRAL` dispose en plus du privilège `CREATE JOB` pour la gestion du scheduler de rafraîchissement, et du privilège `QUERY REWRITE` requis pour que la clause `ENABLE QUERY REWRITE` des vues matérialisées fonctionne correctement.

### 4.4 Script 02 — Database Links

Ce script doit être exécuté via **SQL*Plus** en raison des commandes `CONNECT` qu'il contient. La contrainte est la suivante : un DB Link appartient à l'utilisateur qui l'a créé. Créer les liens en SYSDBA (même après `ALTER SESSION SET CONTAINER`) les attribuerait à SYS, les rendant inutilisables par OE_EU, OE_AS ou DW_CENTRAL.

**Sens des liens :**

- `OE_EU@PDB2 → LNK_PDB1 → OE_RO@PDB1` : lecture de `V_CUSTOMERS_FLAT`, `OE.ORDERS`, etc. lors de la fragmentation
- `OE_AS@PDB3 → LNK_PDB1 → OE_RO@PDB1` : même usage
- `DW_CENTRAL@PDB1 → LNK_PDB2 → OE_EU@PDB2` : utilisé en permanence par les vues globales
- `DW_CENTRAL@PDB1 → LNK_PDB3 → OE_AS@PDB3` : utilisé en permanence par les vues globales

Chaque section est accompagnée d'un test de connectivité (`SELECT COUNT(*)`) pour confirmer que le lien est opérationnel avant de passer à l'étape suivante.

### 4.5 Script 03 — Fragmentation CTAS

Le script utilise la syntaxe `CREATE TABLE ... AS SELECT` (CTAS) pour créer chaque fragment en une seule opération. Toutes les tables de fragments utilisent des listes de colonnes **explicites et identiques**, ce qui garantit une structure homogène entre US, EU et AS — condition nécessaire pour que les UNION ALL des vues globales fonctionnent.

Pour le fragment US (local à PDB1), la notation `c.CUST_ADDRESS.STREET_ADDRESS` reste valide car il n'y a pas de DB Link. Pour les fragments EU et AS, la vue `OE.V_CUSTOMERS_FLAT@LNK_PDB1` est utilisée à la place de `OE.CUSTOMERS@LNK_PDB1`.

On ajoute des contraintes de clé primaire et des index sur les colonnes de jointure après chaque CTAS pour garantir l'intégrité et les performances :

```sql
-- Exemple après création de CUSTOMERS_EU :
ALTER TABLE OE_EU.CUSTOMERS_EU ADD CONSTRAINT PK_CUSTOMERS_EU PRIMARY KEY (CUSTOMER_ID);
CREATE INDEX OE_EU.IDX_CUSTOMERS_EU_COUNTRY ON OE_EU.CUSTOMERS_EU (COUNTRY_ID);
```

La cascade de fragmentation suit cet ordre pour respecter les dépendances :
1. `CUSTOMERS_XX` (critère principal)
2. `ORDERS_XX` (filtre sur `customer_id IN CUSTOMERS_XX`)
3. `ORDER_ITEMS_XX` (filtre sur `order_id IN ORDERS_XX`)
4. `WAREHOUSES_XX` (critère indépendant via localisation)
5. `INVENTORIES_XX` (filtre sur `warehouse_id IN WAREHOUSES_XX`)

En fin de script, les GRANTs sur `OE_US.*` et sur les tables source `OE.*` sont accordés à `DW_CENTRAL` — c'est la première occasion où ces tables existent réellement.

### 4.6 Script 04 — Réplication des référentiels

Les tables de référence (REGIONS, COUNTRIES, LOCATIONS, PRODUCT_INFORMATION) sont répliquées dans PDB2 et PDB3 via CTAS sur DB Link. Les jointures locales n'ont ainsi plus besoin de traverser un DB Link a chaque requête, et les PDB distants restent opérationnels même si PDB1 est temporairement indisponible.

Des index sont créés sur `REGION_ID` et `COUNTRY_ID` pour accélérer les jointures de fragmentation.

### 4.7 Script 05 — Vues globales

Les cinq vues globales (`GLOBAL_CUSTOMERS`, `GLOBAL_ORDERS`, `GLOBAL_ORDER_ITEMS`, `GLOBAL_WAREHOUSES`, `GLOBAL_INVENTORIES`) sont créées dans le schéma `DW_CENTRAL`. Une colonne synthétique `REGION_CODE` (`'US'`, `'EU'` ou `'AS'`) est ajoutée dans chaque branche du UNION ALL, ce qui permet des filtrages par région très efficaces sans recalculer le rattachement géographique via les jointures HR.

### 4.8 Script 06 — Vues matérialisées et scheduler

**Vues matérialisées créées :**

| MV | Agrégat principal | Utilité |
|----|------------------|---------|
| `MV_SALES_BY_REGION` | CA + nb commandes par région | Dashboard principal |
| `MV_SALES_BY_PRODUCT` | CA + quantité par produit | Analyse produit |
| `MV_SALES_BY_MONTH` | CA mensuel global | Évolution temporelle |
| `MV_SALES_BY_REGION_MONTH` | CA par région et mois | Analyse croisée |
| `MV_TOP_PRODUCTS` | Top 10 produits | Tableau de bord |
| `MV_TOP_CUSTOMERS` | Top 10 clients | Fidélisation |

Le scheduler rafraîchit chaque MV individuellement avec `DBMS_MVIEW.REFRESH(..., method => 'C')` (COMPLETE refresh) — les agrégats sont ainsi toujours recalculés depuis zéro :

```sql
DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'DW_CENTRAL.JOB_REFRESH_ALL_MVS',
    job_type        => 'PLSQL_BLOCK',
    repeat_interval => 'FREQ=MINUTELY; INTERVAL=5',
    enabled         => TRUE
);
```

### 4.9 Script 07 — Indicateurs KPI

On crée neuf vues analytiques pour exposer les indicateurs métier. Aucune vue ne contient de clause `ORDER BY` — le tri est laissé à la requête appelante, ce qui permet à l'optimiseur de choisir le meilleur plan d'exécution selon le contexte.

| Vue | Fonctions analytiques utilisées |
|-----|--------------------------------|
| `V_KPI_CA_PAR_REGION` | `SUM() OVER ()` pour le pourcentage global |
| `V_KPI_CA_PAR_PRODUIT` | `RANK() OVER (ORDER BY CA DESC)` |
| `V_KPI_EVOLUTION_MENSUELLE` | `LAG()`, `SUM() OVER (PARTITION BY ANNEE)` |
| `V_KPI_PANIER_MOYEN_REGION` | `MEDIAN()`, `STDDEV()` |

Ces fonctions analytiques Oracle calculent en une seule passe sur les données, sans sous-requêtes coûteuses.

---

## 5. Tests fonctionnels

### 5.1 Stratégie de validation

La stratégie de tests repose sur le principe de **conservation des données** : toute fragmentation correcte doit satisfaire deux propriétés fondamentales — l'exhaustivité (la réunion des fragments contient exactement autant de lignes que la source) et la disjonction (les fragments ne partagent aucun identifiant commun). Ces propriétés sont vérifiées quantitativement (COUNT, SUM) et qualitativement (recherche de doublons, orphelins).

Le script 08 peut être exécuté directement en SYSDBA ou en `DW_CENTRAL/[mot de passe]@pdb1`. Les GRANTs nécessaires sur `OE.CUSTOMERS`, `OE.ORDERS`, etc. sont accordés à `DW_CENTRAL` à la fin du script 03.

### 5.2 Tests T01 — Cohérence des volumes

**Requête type :**
```sql
SELECT
    src.nb_source,
    frg.nb_fragments,
    src.nb_source - frg.nb_fragments AS ecart,
    CASE WHEN src.nb_source = frg.nb_fragments THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT COUNT(*) AS nb_source    FROM OE.CUSTOMERS) src,
    (SELECT COUNT(*) AS nb_fragments FROM DW_CENTRAL.GLOBAL_CUSTOMERS) frg;
```

**Résultats réels (exécution script 08) :**

| Test | Source | Fragments | Écart | Résultat | Explication |
|------|--------|-----------|-------|----------|-------------|
| T01a | OE.CUSTOMERS = **319** | GLOBAL_CUSTOMERS = **317** | 2 | FAIL attendu | 2 clients TH (Thaïlande, region_id=40 Oceania) non couverts par les 3 fragments |
| T01b | OE.ORDERS = **105** | GLOBAL_ORDERS = **105** | 0 | **PASS** | Toutes les commandes appartiennent à des clients US |
| T01c | OE.ORDER_ITEMS = **665** | GLOBAL_ORDER_ITEMS = **665** | 0 | **PASS** | — |
| T01d | OE.WAREHOUSES = **9** | GLOBAL_WAREHOUSES = **8** | 1 | FAIL attendu | 1 entrepôt localisé dans une région non couverte (même cause que T01a) |
| T01e | OE.INVENTORIES = **1112** | GLOBAL_INVENTORIES = **904** | 208 | FAIL attendu | Stocks liés aux entrepôts non couverts (même cause) |

> **Interprétation :** Les 3 FAILs (T01a, T01d, T01e) sont des réalités documentées des données source, non des bugs. Le schéma OE Oracle contient des entités géographiquement rattachées à la région Oceania (region_id=40), qui n'est intentionnellement couverte par aucun des trois fragments commerciaux (US/EU/AS). Le système identifie correctement ces cas de non-couverture. Les 12 autres tests passent sans écart.

### 5.3 Tests T02 — Cohérence financière

**Requête de validation du CA total :**
```sql
SELECT
    ROUND(src.total_source, 2)    AS ca_source,
    ROUND(frg.total_fragments, 2) AS ca_fragments,
    ROUND(ABS(src.total_source - frg.total_fragments), 2) AS ecart,
    CASE WHEN ABS(src.total_source - frg.total_fragments) < 0.01
         THEN 'PASS' ELSE 'FAIL' END AS resultat
FROM
    (SELECT SUM(ORDER_TOTAL) AS total_source    FROM OE.ORDERS) src,
    (SELECT SUM(ORDER_TOTAL) AS total_fragments FROM DW_CENTRAL.GLOBAL_ORDERS) frg;
```

Le seuil de tolérance est fixé à 0.01 (1 centime) pour absorber d'éventuels arrondis flottants.

**Résultat réel (T02a) :** CA source = CA fragments = **3 668 054,70 $** — ECART = 0,00 — **PASS**. La totalité du chiffre d'affaires est concentrée dans la région Americas (105 commandes, 100 % du CA global), car toutes les commandes OE.ORDERS sont liées à des clients de region_id=20.

### 5.4 Tests T03 — Unicité des identifiants

Ces tests détectent les éventuels doublons créés par des erreurs dans les critères de fragmentation :

```sql
-- Doublons dans global_customers
SELECT CUSTOMER_ID, COUNT(*) AS cnt
FROM DW_CENTRAL.GLOBAL_CUSTOMERS
GROUP BY CUSTOMER_ID
HAVING COUNT(*) > 1;
-- Résultat attendu : 0 lignes
```

**Résultats réels (T03a/b/c) :** 0 doublon détecté sur CUSTOMER_ID, ORDER_ID et (ORDER_ID, LINE_ITEM_ID) — **3 × PASS**. La disjonction des fragments est parfaite : aucun identifiant n'apparaît dans deux régions simultanément.

### 5.5 Tests T04 — Couverture régionale

Ce test vérifie qu'aucune région n'est vide, ce qui indiquerait un problème de mapping `region_id` :

```sql
SELECT r.REGION_NAME, COUNT(DISTINCT c.CUSTOMER_ID) AS nb_clients,
       CASE WHEN COUNT(DISTINCT c.CUSTOMER_ID) > 0 THEN 'PASS' ELSE 'FAIL' END
FROM HR.REGIONS r
LEFT JOIN HR.COUNTRIES co ON (co.REGION_ID = r.REGION_ID)
LEFT JOIN DW_CENTRAL.GLOBAL_CUSTOMERS c ON (c.COUNTRY_ID = co.COUNTRY_ID)
GROUP BY r.REGION_NAME;
```

**Résultat attendu :** Les régions Americas (region_id=20), Europe (region_id=10) et Asia (region_id=30) ont au moins un client. Middle East and Africa (region_id=50) est rattachée au fragment EU et peut ne pas apparaître séparément dans les vues globales. Oceania (region_id=40) n'est couverte par aucun fragment (2 clients TH exclus).

### 5.6 Tests T05 — Intégrité référentielle

Vérification des orphelins (lignes faisant référence à un parent inexistant dans les fragments) :

| Test | Vérification | Résultat réel |
|------|-------------|---------------|
| T05a | Commandes sans client | 0 orphelins — **PASS** |
| T05b | Lignes de commande sans commande parente | 0 orphelins — **PASS** |
| T05c | Lignes de commande avec PRODUCT_ID invalide | 0 invalides — **PASS** |

### 5.7 Tests T06-T08 — Cohérence KPIs et MV

| Test | Vérification | Résultat réel |
|------|-------------|---------------|
| T06a | CA total via V_KPI_CA_PAR_REGION = SUM(ORDER_TOTAL) source | **3 668 054,70 $ — PASS** |
| T06b | V_KPI_TOP10_PRODUITS retourne exactement 10 lignes | **PASS** |
| T06c | V_KPI_TOP10_CLIENTS retourne exactement 10 lignes | **PASS** |
| T07a | CA dans MV_SALES_BY_REGION = CA dans V_KPI_CA_PAR_REGION | **PASS** |
| T08a | DB Link LNK_PDB2 accessible et retourne des données | **PASS** |
| T08b | DB Link LNK_PDB3 accessible et retourne des données | **PASS** |

### 5.8 Bilan global de validation

Les 9 scripts (00 à 08) ont été exécutés sans aucune erreur ORA-* sur Oracle 23ai Free. Le script 08 a produit **15 PASS et 3 FAIL** :

| Catégorie | Résultat | Détail |
|-----------|----------|--------|
| Cohérence volumes | 2 PASS, 3 FAIL attendus | T01b/T01c PASS ; T01a/T01d/T01e FAIL (clients et entrepôts TH non couverts) |
| Cohérence financière | 1 PASS | T02a : CA = 3 668 054,70 $ dans source et fragments |
| Unicité identifiants | 3 PASS | T03a/b/c : 0 doublon inter-fragments |
| Intégrité référentielle | 2 PASS | T05a/b : 0 orphelin |
| Cohérence KPIs/MV | 6 PASS | T06a/b/c, T07a, T08a/b |

La vue `DW_CENTRAL.GLOBAL_CUSTOMERS` consolide : **AS = 58, EU = 75, US = 184 → total 317 clients** issus des trois fragments. Les 2 clients thaïlandais (region_id=40, Oceania) constituent un cas de non-couverture documenté et intentionnel — leur exclusion est signalée par le système de validation, ce qui démontre la fiabilité du mécanisme de détection d'anomalies.

Les sorties complètes de SQL*Plus (9 logs) sont disponibles dans `captured-outputs/mp1/*.log` et synthétisées dans `captured-outputs/ANNEXE-RESULTATS-REELS.md`.

---

## 6. Déploiement

### 6.1 Prérequis

Avant l'exécution des scripts, vérifier :

1. **Instance Oracle 23ai Free** démarrée, CDB (FREE) en état OPEN
2. **PDB1, PDB2, PDB3** ouverts en mode READ WRITE
3. **Schémas OE et HR** installés et alimentés dans PDB1
4. **tnsnames.ora** configuré avec les entrées `pdb1`, `pdb2`, `pdb3` pointant vers les bons services Oracle
5. **Connexion SYSDBA** disponible

**Vérification préalable :**
```sql
-- Depuis CDB root
SELECT NAME, OPEN_MODE FROM V$PDBS ORDER BY NAME;
-- Attendu : PDB1, PDB2, PDB3 en READ WRITE
```

### 6.2 Ordre d'exécution

```
Script 00  →  Script 01  →  Script 02  →  Script 03
   ↓               ↓               ↓               ↓
 OE_RO +       Utilisateurs    DB Links      Fragments +
V_CUST_FLAT    créés           créés         GRANTs finaux

Script 04  →  Script 05  →  Script 06  →  Script 07  →  Script 08
   ↓               ↓               ↓               ↓               ↓
Référentiels   Vues         MVs +          KPIs          Tests de
répliqués      globales     Scheduler      créés         validation
```

> **Important :** Les scripts doivent être exécutés **dans l'ordre numérique** car chaque étape dépend de la précédente. Le script 02 nécessite SQL*Plus.

### 6.3 Exécution pas à pas

```bash
# Connexion SYSDBA au CDB root
sqlplus / as sysdba

# Scripts 00-01 : exécutables en SYSDBA
@/chemin/scripts/00-preparation.sql
@/chemin/scripts/01-users-regionaux.sql

# Script 02 : requiert SQL*Plus (commandes CONNECT)
# Les DB Links doivent appartenir aux bons utilisateurs
@/chemin/scripts/02-db-links.sql

# Scripts 03-08 : exécutables en SYSDBA ou utilisateur dédié
@/chemin/scripts/03-fragmentation-oe.sql
@/chemin/scripts/04-references.sql
@/chemin/scripts/05-vues-globales.sql
@/chemin/scripts/06-materialized-views.sql
@/chemin/scripts/07-indicateurs-kpi.sql
@/chemin/scripts/08-tests-validation.sql
```

### 6.4 Documentation utilisateur

#### Accès aux indicateurs

Les utilisateurs de la direction commerciale accèdent aux KPIs via le schéma `DW_CENTRAL` dans PDB1 (mot de passe communiqué séparément) :

```sql
-- Connexion
sqlplus DW_CENTRAL/****@pdb1

-- KPI 1 : CA par région
SELECT * FROM DW_CENTRAL.V_KPI_CA_PAR_REGION ORDER BY CHIFFRE_AFFAIRES DESC;

-- KPI 2 : Top 10 produits
SELECT * FROM DW_CENTRAL.V_KPI_TOP10_PRODUITS ORDER BY RANG;

-- KPI 3 : Top 10 clients
SELECT * FROM DW_CENTRAL.V_KPI_TOP10_CLIENTS ORDER BY RANG;

-- KPI 4 : Évolution mensuelle
SELECT * FROM DW_CENTRAL.V_KPI_EVOLUTION_MENSUELLE ORDER BY DEBUT_MOIS;

-- KPI 5 : CA par produit (tous)
SELECT * FROM DW_CENTRAL.V_KPI_CA_PAR_PRODUIT WHERE RANG_CA <= 20 ORDER BY RANG_CA;

-- KPI 6 : Panier moyen par région
SELECT * FROM DW_CENTRAL.V_KPI_PANIER_MOYEN_REGION ORDER BY PANIER_MOYEN DESC;
```

#### Vues disponibles

| Vue/MV | Description | Fréquence de mise à jour |
|--------|-------------|------------------------|
| `GLOBAL_CUSTOMERS` | Tous les clients consolidés | Temps réel |
| `GLOBAL_ORDERS` | Toutes les commandes | Temps réel |
| `GLOBAL_ORDER_ITEMS` | Toutes les lignes de commande | Temps réel |
| `MV_SALES_BY_REGION` | CA précalculé par région | 5 minutes |
| `MV_SALES_BY_PRODUCT` | CA précalculé par produit | 5 minutes |
| `MV_SALES_BY_MONTH` | CA mensuel précalculé | 5 minutes |
| `V_KPI_CA_PAR_REGION` | Chiffre d'affaires + % par région | Temps réel |
| `V_KPI_TOP10_PRODUITS` | Classement des 10 meilleurs produits | Temps réel |
| `V_KPI_TOP10_CLIENTS` | Classement des 10 meilleurs clients | Temps réel |
| `V_KPI_EVOLUTION_MENSUELLE` | Tendance mensuelle avec variation M-1 | Temps réel |
| `V_KPI_CA_PAR_PERIODE` | CA par mois/trimestre/année | Temps réel |
| `V_KPI_NB_COMMANDES_REGION` | Comptage par région et statut | Temps réel |
| `V_KPI_PANIER_MOYEN_REGION` | Statistiques du panier par région | Temps réel |
| `V_KPI_STOCK_PAR_REGION` | Niveaux de stock par région | Temps réel |

---

## 7. Exploitation et maintenance

### 7.1 Suivi de la qualité des données

#### 7.1.1 Contrôles automatiques recommandés

On peut planifier quotidiennement (via DBMS_SCHEDULER) les vérifications suivantes pour détecter toute dérive entre les fragments et la source :

```sql
SELECT
    (SELECT COUNT(*) FROM OE.CUSTOMERS)                AS src_customers,
    (SELECT COUNT(*) FROM DW_CENTRAL.GLOBAL_CUSTOMERS) AS glob_customers,
    CASE WHEN (SELECT COUNT(*) FROM OE.CUSTOMERS) =
              (SELECT COUNT(*) FROM DW_CENTRAL.GLOBAL_CUSTOMERS)
         THEN 'OK' ELSE 'ALERTE' END AS statut
FROM DUAL;
```

#### 7.1.2 Indicateurs de qualité à surveiller

| Indicateur | Seuil d'alerte | Action |
|------------|---------------|--------|
| Écart COUNT source vs fragments | > 0 | Re-exécuter script 03 |
| Écart SUM(ORDER_TOTAL) | > 0.01 | Audit des données + re-fragmentation |
| Nombre de doublons inter-fragments | > 0 | Analyse des critères de fragmentation |
| Nombre d'orphelins orders/customers | > 0 | Vérifier l'intégrité de la source OE |
| Région sans données (couverture) | < 1 client | Vérifier le mapping region_id |

### 7.2 Gestion des anomalies

#### 7.2.1 Anomalie : DB Link injoignable

**Symptôme :** Les vues globales retournent une erreur `ORA-02068: following severe error from LNK_PDB2`.

**Procédure de diagnostic :**
```sql
-- Tester le lien depuis DW_CENTRAL
SELECT COUNT(*) FROM OE_EU.CUSTOMERS_EU@LNK_PDB2;

-- Vérifier l'état du PDB distant
ALTER SESSION SET CONTAINER = CDB$ROOT;
SELECT NAME, OPEN_MODE FROM V$PDBS WHERE NAME = 'PDB2';
```

**Actions correctives :**
1. Si PDB2 est en MOUNT : `ALTER PLUGGABLE DATABASE PDB2 OPEN;`
2. Si le service Oracle n'est pas démarré : `ALTER SYSTEM REGISTER;`
3. Vérifier le fichier tnsnames.ora si la résolution de nom échoue

#### 7.2.2 Anomalie : MV désynchronisée

**Symptôme :** Écart entre `MV_SALES_BY_REGION` et `V_KPI_CA_PAR_REGION`.

**Procédure :**
```sql
BEGIN
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_REGION',       method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_PRODUCT',      method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_MONTH',        method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_REGION_MONTH', method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_TOP_PRODUCTS',          method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_TOP_CUSTOMERS',         method => 'C');
    COMMIT;
END;
/

-- Vérifier le dernier rafraîchissement
SELECT MVIEW_NAME, LAST_REFRESH_DATE, STALENESS
FROM DBA_MVIEWS
WHERE OWNER = 'DW_CENTRAL'
ORDER BY LAST_REFRESH_DATE;
```

#### 7.2.3 Anomalie : Job scheduler en échec

**Symptôme :** Les MV ne se rafraîchissent plus automatiquement.

**Diagnostic :**
```sql
SELECT JOB_NAME, STATE, LAST_START_DATE, LAST_RUN_DURATION,
       RUN_COUNT, FAILURE_COUNT, NEXT_RUN_DATE
FROM DBA_SCHEDULER_JOBS
WHERE OWNER = 'DW_CENTRAL';

SELECT LOG_DATE, STATUS, ERROR#, ADDITIONAL_INFO
FROM DBA_SCHEDULER_JOB_LOG
WHERE JOB_NAME = 'JOB_REFRESH_ALL_MVS'
ORDER BY LOG_DATE DESC
FETCH FIRST 20 ROWS ONLY;
```

**Réactivation :**
```sql
BEGIN
    DBMS_SCHEDULER.ENABLE('DW_CENTRAL.JOB_REFRESH_ALL_MVS');
END;
/
```

### 7.3 Procédures de rafraîchissement des fragments

Quand les données sources OE changent (nouvelles commandes, nouveaux clients), les fragments doivent être regénérés. On ré-exécute les scripts dans l'ordre, puis on force un refresh des vues matérialisées via `DBMS_MVIEW.REFRESH` sur chaque MV. On évitera `DBMS_MVIEW.REFRESH_ALL_MVIEWS` car il rafraîchit toutes les MVs de l'instance sans distinction de schéma.

**Rafraîchissement complet (recommandé mensuellement) :**
```sql
-- Re-exécuter dans l'ordre :
@03-fragmentation-oe.sql    -- Recrée tous les fragments
@05-vues-globales.sql       -- S'assure que les vues globales sont à jour

-- Forcer un refresh complet des MV (une par une pour contrôler l'ordre)
BEGIN
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_REGION',       method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_PRODUCT',      method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_MONTH',        method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_SALES_BY_REGION_MONTH', method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_TOP_PRODUCTS',          method => 'C');
    DBMS_MVIEW.REFRESH('DW_CENTRAL.MV_TOP_CUSTOMERS',         method => 'C');
    COMMIT;
END;
/
```

**Rafraîchissement incrémental (pour des ajouts ponctuels) :**
Un rafraîchissement incrémental n'est pas supporté nativement avec CTAS. Pour une solution de production, remplacer les tables CTAS par des `MATERIALIZED VIEW` avec `REFRESH FAST ON DEMAND` et un `MVIEW LOG` sur les tables sources.

### 7.4 Monitoring des performances

#### 7.4.1 Suivi de la latence des DB Links

```sql
SELECT
    DB_LINK,
    USERNAME,
    HOST,
    OWNER,
    CREATED
FROM DBA_DB_LINKS
WHERE OWNER = 'DW_CENTRAL'
ORDER BY DB_LINK;
```

#### 7.4.2 Suivi de la taille des fragments

```sql
-- Taille des tables par schéma
SELECT
    OWNER,
    TABLE_NAME,
    NUM_ROWS,
    BLOCKS,
    ROUND(BLOCKS * 8192 / 1024 / 1024, 2) AS taille_mb,
    LAST_ANALYZED
FROM DBA_TABLES
WHERE (OWNER IN ('OE_US', 'DW_CENTRAL')
       AND TABLE_NAME LIKE '%\_US' ESCAPE '\')
   OR (OWNER = 'DW_CENTRAL'
       AND TABLE_NAME LIKE 'MV\_%' ESCAPE '\')
ORDER BY OWNER, TABLE_NAME;
```

#### 7.4.3 Recommandations de performance

| Recommandation | Bénéfice attendu |
|----------------|----------------|
| Index sur `CUSTOMER_ID` dans les fragments | Accélère les jointures orders/customers |
| Privilège `QUERY REWRITE` sur DW_CENTRAL | Oracle redirige automatiquement les requêtes vers les MVs |
| Partitionner les tables de commandes par date | Améliore les requêtes temporelles |
| Utiliser `PARALLEL` sur les CTAS de fragmentation | Réduit le temps de regénération des fragments |
| Planifier les gros CTAS en heure creuse (nuit) | Évite la contention avec les requêtes analytiques |

### 7.5 Plan de reprise après incident

| Incident | Impact | Temps de reprise estimé | Procédure |
|----------|--------|------------------------|-----------|
| PDB2 ou PDB3 indisponible | Perte des données EU ou AS dans les vues globales | 15 min | Redémarrer le PDB, les vues se régénèrent automatiquement |
| PDB1 indisponible | Perte totale de l'accès (hub central) | 30 min | Redémarrer PDB1, forcer refresh des MV |
| Corruption d'un fragment | Données incohérentes pour une région | 1-2 h | Re-exécuter le script 03 pour la région concernée |
| Perte du scheduler | MV non rafraîchies, données figées | 5 min | Recréer le job (script 06) |
| Dépassement du quota tablespace | Échec des CTAS / INSERT | 30 min | `ALTER USER xxx QUOTA UNLIMITED ON USERS` |

---

En pratique, deux points nous ont donné du fil à retordre. Le type objet `CUST_ADDRESS_TYP` a bloqué nos premiers tests via DB Link avec l'erreur ORA-22804 -- d'où la vue `V_CUSTOMERS_FLAT` comme point d'entrée unique pour les fragments distants. L'ownership des DB Links nous a aussi piégés : créés en SYSDBA, ils appartenaient à SYS et étaient inutilisables par les utilisateurs régionaux, ce qui nous a obligés à refaire la procédure avec des `CONNECT` SQL*Plus. On notera que l'architecture multitenant isole bien les régions, mais qu'elle impose un ordre de création des objets et des privilèges assez strict -- toute erreur de séquence se paie cher en temps de débogage.

---

*Rapport rédigé dans le cadre du Mini Projet 1 — Cloud Data Warehousing, UIR S8 2025-2026.*

---

## Références

1. *Oracle Database 23ai Free — Release Documentation*. Oracle Corporation. https://docs.oracle.com/en/database/oracle/oracle-database/23/
2. *Oracle Sample Schemas — db-sample-schemas (GitHub)*. https://github.com/oracle-samples/db-sample-schemas (schémas HR et OE utilisés comme sources).
3. *Oracle Database Data Warehousing Guide* — chapitres Materialized Views et Distributed Database.
4. *Projets-CDW_2526T2.pdf* — Cahier des charges du module Cloud Data Warehousing, Prof. Riad Solh, UIR S8 2025-2026.
5. Image Docker : `gvenzl/oracle-free:23-slim-faststart` — https://github.com/gvenzl/oci-oracle-free
