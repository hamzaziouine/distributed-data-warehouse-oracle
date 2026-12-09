# Distributed Multi-Tenant Data Warehouse on Oracle 23ai

A three-phase enterprise data-warehouse build targeting **3 isolated PDBs** (Pluggable Databases) federated through a central consolidation layer, using Oracle 23ai Free running in Docker.

All three projects run end to end on Oracle 23ai Free: 33 SQL scripts execute without ORA- errors. The final validation script reports 16 PASS / 7 FAIL; each FAIL is traced to the sample data in the report (for example one employee with no department).

## What's inside

| Project | What it solves | Scripts | Rows touched |
|---|---|---|---|
| **Mini-Projet 1** | Horizontal fragmentation of OE schema by `country_region_id` (Americas / EMEA / APAC) across 3 PDBs | 9 SQL | 317 customers, $3.67M Americas CA |
| **Mini-Projet 2** | Hybrid horizontal + vertical fragmentation of HR schema, with salary masking in non-headquarters PDBs | 10 SQL | 107 employees (71 AMER / 36 EMEA / 0 APAC) |
| **Projet Final** | Consolidation: OE + HR + SH data unified into `DW_CENTRAL` via DB links, 6 SH analytic views, scheduler jobs, optimization indexes | 14 SQL | 918,843 `GLOBAL_SALES_ENRICHED` rows |

## Architecture

```
                    ┌──────────────────────────────┐
                    │     CDB (Container DB)       │
                    │     Oracle 23ai Free         │
                    └──────────────────────────────┘
                              │
            ┌─────────────────┼─────────────────┐
            ▼                 ▼                 ▼
   ┌────────────────┐ ┌────────────────┐ ┌────────────────┐
   │  PDB_AMERICAS  │ │   PDB_EMEA     │ │   PDB_APAC     │
   │  region_id=1   │ │  region_id=2   │ │  region_id=3   │
   │  OE+HR (full)  │ │  OE+HR (mask)  │ │  OE+HR (mask)  │
   └────────────────┘ └────────────────┘ └────────────────┘
            │                 │                 │
            └────────►  DB Links  ◄─────────────┘
                              │
                              ▼
                    ┌──────────────────────────────┐
                    │      DW_CENTRAL              │
                    │  • Consolidated facts        │
                    │  • SH analytic views (×6)    │
                    │  • Materialized views        │
                    │  • Scheduler jobs            │
                    │  • Optimization indexes      │
                    └──────────────────────────────┘
```

## Stack

| Layer | Tech |
|---|---|
| Database | Oracle Database 23ai Free, Multitenant |
| Runtime | Docker (`gvenzl/oracle-free:23-slim-faststart`) |
| Schemas | Oracle Sample Schemas (OE, HR, SH) |
| Fragmentation | Horizontal partitioning by region; vertical masking via views |
| Federation | DB links (read-only user `OE_RO` in mini-project 1; PUBLIC links as SYSTEM in the final project, listed as a limitation in the report) |
| Reporting | PDF generator (Pandoc + Playwright) |

## Validation evidence

- **Mini-Projet 1**: `GLOBAL_CUSTOMERS = 317` (184 US / 75 EU / 58 AS / 2 TH unmapped). Americas CA = $3,668,054.70.
- **Mini-Projet 2**: 107 source employees, 106 in `EMPLOYEES_GLOBAL` (employee #178 has no department). `SALARY` masked in PDB2/PDB3 via column-level views.
- **Projet Final**: `GLOBAL_SALES_ENRICHED = 918,843` rows. All 6 SH analytic views built. All KPIs computed. Scheduler jobs registered. Optimization indexes created.

Execution logs are not published; figures come from the reports in `projects/*/rapport/`.

## Browse the SQL

- [`projects/mini-projet-1/scripts/`](projects/mini-projet-1/scripts/)
- [`projects/mini-projet-2/scripts/`](projects/mini-projet-2/scripts/)
- [`projects/projet-final/scripts/`](projects/projet-final/scripts/)

Good entry points: [`03-fragmentation-oe.sql`](projects/projet-final/scripts/03-fragmentation-oe.sql), [`07-materialized-views.sql`](projects/projet-final/scripts/07-materialized-views.sql), [`08-scheduler-jobs.sql`](projects/projet-final/scripts/08-scheduler-jobs.sql), [`12-tests-validation.sql`](projects/projet-final/scripts/12-tests-validation.sql).

Passwords such as `Welcome1` are throwaway values for a local container.

## Layout

Reports are in French, sources in `projects/*/rapport/*.md`.

```
projects/
├── mini-projet-1/
│   ├── scripts/        9 SQL files (00..08): provisioning, fragmentation, views, tests
│   └── rapport/        rapport-mini-projet-1.md + .html
├── mini-projet-2/
│   ├── scripts/        10 SQL files (00..09): HR hybrid fragmentation + masking
│   └── rapport/        rapport-mini-projet-2.md + .html
├── projet-final/
│   ├── scripts/        14 SQL files (00..13): consolidation, DB links, MVs, jobs
│   └── rapport/        rapport-projet-final.md + .html
├── pdf-generator/      Markdown → Pandoc → Playwright → styled PDF pipeline
└── slides_pretty/      Defense slides
```

## Reproducing

```bash
# 1. Pull Oracle 23ai Free image (~6.4 GB)
docker pull gvenzl/oracle-free:23-slim-faststart

# 2. Spin up CDB + 3 PDBs (see scripts in each project)
cd projects/mini-projet-1/scripts
sqlplus / as sysdba @00-preparation.sql
# ... (full sequence in each project's scripts/)

# 3. Run each project's scripts top-to-bottom and capture logs
# 4. Build PDFs
cd projects/pdf-generator && node generate_pretty.js all
```

## Context

Academic project — UIR ESIN 4A, Cloud Data Warehousing. Submitted 2026-05-17, defended 2026-05-20.
Team: Ziouine, Nacir, Taroujena.

Code is MIT licensed. Reports and slides remain the team's.
