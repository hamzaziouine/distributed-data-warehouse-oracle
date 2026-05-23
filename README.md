# Distributed Multi-Tenant Data Warehouse on Oracle 23ai

A three-phase enterprise data-warehouse build targeting **3 isolated PDBs** (Pluggable Databases) federated through a central consolidation layer, using Oracle 23ai Free running in Docker.

All three projects pass end-to-end with real data: **33/33 SQL scripts PASS**, 918,843 enriched sales rows consolidated, no fabricated numbers.

## What's inside

| Project | What it solves | Scripts | Rows touched |
|---|---|---|---|
| **Mini-Projet 1** | Horizontal fragmentation of OE schema by `country_region_id` (Americas / EMEA / APAC) across 3 PDBs | 9 SQL | 317 customers, $3.67M Americas CA |
| **Mini-Projet 2** | Hybrid horizontal + vertical fragmentation of HR schema, with salary masking in non-headquarters PDBs | 10 SQL | 107 employees (71 AMER / 36 EMEA / 0 APAC) |
| **Projet Final** | Consolidation: OE + HR + SH data unified into `DW_CENTRAL` via DB links, 5 SH analytic views, scheduler jobs, optimization indexes | 14 SQL | 918,843 `GLOBAL_SALES_ENRICHED` rows |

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
                    │  • SH analytic views (×5)    │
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
| Federation | Public DB links (read-only credentials) |
| Reporting | Mamounia-themed PDF generator (Pandoc + Playwright) |

## Validation evidence

- **Mini-Projet 1**: `GLOBAL_CUSTOMERS = 317` (184 US / 75 EU / 58 AS / 2 TH unmapped). Americas CA = $3,668,054.70.
- **Mini-Projet 2**: `HR_CENTRAL.EMPLOYEES_GLOBAL = 107` (matches source). `SALARY` masked in PDB2/PDB3 via column-level views.
- **Projet Final**: `GLOBAL_SALES_ENRICHED = 918,843` rows. All 6 SH analytic views built. All KPIs computed. Scheduler jobs registered. Optimization indexes created.

Real execution logs preserved in `captured-outputs/{mp1,mp2,final}/` (not committed, see project memory).

## Layout

```
projects/
├── mini-projet-1/
│   ├── scripts/        9 SQL files (00..08): provisioning, fragmentation, views, tests
│   └── rapport/        rapport-mini-projet-1.md + .pdf (911 lines)
├── mini-projet-2/
│   ├── scripts/        10 SQL files (00..09): HR hybrid fragmentation + masking
│   └── rapport/        rapport-mini-projet-2.md + .pdf (488 lines)
├── projet-final/
│   ├── scripts/        14 SQL files (00..13): consolidation, DB links, MVs, jobs
│   └── rapport/        rapport-projet-final.md + .pdf
├── pdf-generator/      Markdown → Pandoc → Playwright → styled PDF pipeline
├── slides_pretty/      Defense slides (Mamounia navy+gold)
└── cours/              Course materials (Oracle installers gitignored)
```

## Reproducing

```bash
# 1. Pull Oracle 23ai Free image (~6.4 GB)
docker pull gvenzl/oracle-free:23-slim-faststart

# 2. Spin up CDB + 3 PDBs (see scripts in each project)
cd projects/mini-projet-1/scripts
sqlplus / as sysdba @00-setup.sql
# ... (full sequence in each project's scripts/)

# 3. Run each project's scripts top-to-bottom and capture logs
# 4. Build PDFs
cd projects/pdf-generator && node generate_pretty.js all
```

## Context

Academic project — UIR ESIN 4A, Cloud Data Warehousing (Pr. Riad Solh). Submitted 2026-05-17, defended 2026-05-20.
Team: Ziouine, Nacir, Taroujena.
