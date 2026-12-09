# Snowflake to dbt: Marketing Data Mart

Migration of the J.Crew (JC) and Madewell (MW) marketing stored procedures
(`EDW_MARKETING_PRD.XFRM.USP_POPULATE_*`) into a dbt project on Snowflake.
Each stored procedure that used to rebuild a reporting table (`EDW_MARKETING_PRD.RPT.*`) is now one or more dbt models,
with the same business logic, tested against the legacy output.

## What is in this repository

| Path | What it contains |
|---|---|
| `marketing_dbt/` | The dbt project (models, macros, config). See `marketing_dbt/README.md` for setup and commands |
| `Stored Procedures/` | The 27 legacy stored procedure definitions, kept as the source of truth for the migration |
| `dbt-model-documentation/` | Model-level documentation |
| `best_practices.md` | Modelling and naming conventions followed in the project |
| `dependency-graph.md`, `Report Dependency.md`, `marketing-dependency-explorer.html` | Model and report dependency maps |
| `Marketing Mart Architecture and Execution Flow.png` | Architecture and execution flow diagram |
| `Marketing Semantic Model.bim` | Power BI semantic model that reads the marts |
| `Outcomes.xlsx`, `Report Information.xlsx` | Validation outcomes and report inventory |

## Architecture

```
sources  ->  staging (views)  ->  intermediate (views / incremental)  ->  marts (tables)  ->  Power BI
```

| Layer | Path | Purpose |
|---|---|---|
| Staging | `models/staging/<source>/` | One model per source table. Select and rename only |
| Intermediate | `models/intermediate/<domain>/` | Logic shared by more than one model, and persisted history such as weekly loyalty snapshots |
| Marts | `models/marts/<domain>/` | One model per legacy output table: `dim_*` and `fct_*` |

Domains: customer, loyalty, sales, shared, web analytics, and the semantic-model views.
JC (`CDP_JC`, Passport) and MW (`CDP`, Insider) are separate models with `__jc` and `__mw` suffixes.

## Main outputs

| Area | Key models |
|---|---|
| Sales | `fct_transaction__jc`, `fct_transaction__mw`, `fct_transaction_business__*`, `fct_business_monthly_summary__*`, `dim_transaction_*` |
| Customer | `dim_customer__jc`, `dim_customer__mw`, `dim_customer_store_preference__*`, `dim_passport_customer`, `dim_madewell_customer` |
| Loyalty | `fct_marketing_loyalty__*`, `fct_transaction_loyalty_tier__*`, `fct_customer_weekly_loyalty_tier__*`, `fct_coupon_usage__*` |
| Web analytics (GA4) | `fct_ga4_*`, `dim_ga4_*` |
| Shared dimensions | `dim_marketing_date`, `dim_promo`, `dim_ga_channel`, `dim_organization`, `dim_marketing_product`, `dim_master_customer_key` |

## Getting started

```powershell
cd marketing_dbt
py -3.12 -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
. .\scripts\set-env.ps1        # warehouse, database, dev schema, key passphrase
. .\scripts\activate-dbt.ps1
dbt deps
dbt debug
dbt build -s +fct_transaction__jc
```

Authentication is key-pair based. `profiles.yml` and the environment script are git-ignored and must not be committed.

## Run logging

Every dbt run is recorded in `EDW_MARKETING.DBT_MARKETING.DBT_RUN_LOG`, one row per model per run.

- A project-level pre-hook (`log_model_start`) writes a `RUNNING` row with the start time when each model begins.
- The `on-run-end` hook (`log_run_results`) updates each row with the final status, end time, seconds and rows affected.
  Failed and skipped models are logged too.
- Both are configured once in `marketing_dbt/dbt_project.yml` and apply to all models. The macros are in `macros/run_logging.sql`.

```sql
select model_name, status, start_time, end_time, execution_seconds, rows_affected
from EDW_MARKETING.DBT_MARKETING.DBT_RUN_LOG
order by start_time desc;
```

## How it was validated

Each migrated model is compared with its legacy table using row-by-row `EXCEPT` queries in both directions.
Float columns are rounded before comparing, because float sums can differ at about 1e-13 between builds.
Compare both sides built at the same time from the same sources: differences are most often caused by source timing, not logic.

Known behaviour to be aware of:

- The legacy procedures use `CREATE OR REPLACE TABLE`, a full rebuild. The transaction facts are therefore full tables in dbt, to match.
- The legacy GA4 session pick for a transaction is not deterministic, so a handful of transactions can differ in channel or geography between builds.
- Some models are incremental with `full_refresh=false`, such as the weekly loyalty history. A normal run does not reload their history.

## Conventions

- Hard-coded literals from the procedures (fiscal years, cutover dates, thresholds) are `vars` in `dbt_project.yml`.
- Shared SQL lives in `macros/`: channel classification, hash keys, loyalty tier codes, GA4 keys.
- Any intentional difference from the procedure logic is marked in the SQL with `-- NOTE legacy difference:`.
- In dev, schemas are prefixed with the target schema. In prod they are used as-is.
