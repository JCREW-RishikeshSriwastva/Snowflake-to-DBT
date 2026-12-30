# Marketing dbt project

Replaces the marketing stored procedures (`EDW_MARKETING_PRD.XFRM.USP_POPULATE_*`, in `../Stored Procedures/`)
with a standalone dbt project on the CDP 1.0 sources. **Not yet built or validated in Snowflake.**

## Setup (PowerShell)

```powershell
cd marketing_dbt
py -3.12 -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
. .\scripts\set-env.ps1        # prompts for warehouse, database, dev schema, key passphrase
. .\scripts\activate-dbt.ps1   # activates .venv and points DBT_PROFILES_DIR here
dbt deps
dbt debug
```

`profiles.yml` (git-ignored) uses key-pair auth from the `SNOWFLAKE_*` variables set by `set-env.ps1`.

## Common commands

| Command | Purpose |
|---|---|
| `dbt parse` | Validate SQL/Jinja/YAML without Snowflake |
| `dbt build -s +dim_customer__jc` | Build a mart and everything upstream, then test |
| `dbt compile -s fct_transaction__jc` | Write the final SQL to `target/compiled/` |
| `dbt docs generate; dbt docs serve` | Browse models and lineage |

## Architecture

```
sources (_src_*.yml) -> staging (views) -> intermediate (views / ephemeral / incremental) -> marts (tables / incremental / views) -> Power BI
```

| Layer | Path | Rule |
|---|---|---|
| Staging | `models/staging/<source>/stg_<source>__<table>` | 1:1 with a source table: select and rename only, no joins or business logic |
| Intermediate | `models/intermediate/<domain>/int_*` | Business transformations including joins, aggregations, and classifications. Single-use queries are ephemeral, shared queries default to views, and weekly snapshot inputs persist history. |
| Marts | `models/marts/<domain>/dim_*`, `fct_*`, and `vw_*` | Published relations with materialization, incremental load settings, and hooks. |

- J.Crew/Factory (`CDP_JC`, Passport) and Madewell (`CDP`, Insider) are separate models with `__jc` / `__mw` suffixes.
- All model layers inherit `+schema: marketing`. Non-production targets use `<target.schema>_MARKETING` (e.g. `EDW_MARKETING.DBT_MARKETING` for the current dev profile); production uses `MARKETING`. Source locations are unchanged.
- Before the first consolidated dev build, copy both `INT_LOYALTY_SNAPSHOTS_{JC,MW}__FILTERED_TO_WEEK_END` tables from `DBT_INT_MARKETING` into `DBT_MARKETING` without overwriting existing history. Verify row counts by week and date ranges against the originals. Keep the old schemas until validation is complete.
- Bootstrap staging and required intermediate inputs for both brands before running brand-only refreshes. Shared models can depend on inputs outside the selected tag. Check external validation queries for old schema references before relying on BVT results.
- Hard-coded literals from the procedures (fiscal years, cutovers, thresholds) are `vars` in `dbt_project.yml`.
- Incremental SQL that needs the existing published relation, such as stable key allocation, lives in `macros/intermediate/`. Marts pass in the relation and incremental mode.
- Shared SQL lives in `macros/`: channel classification, hash keys, loyalty tier codes, welcome-series emails, GA4 keys.
- Any intentional deviation from procedure logic is marked in SQL with `-- NOTE legacy difference:`.

### Shared intermediate models

| Model | Used by |
|---|---|
| `int_calendar__enriched`, `__fiscal_windows`, `__fiscal_period_ends` | Almost every mart (single fiscal calendar) |
| `int_customer_loyalty_signups_{jc,mw}__deduplicated` | Customer dims and transaction facts |
| `int_loyalty_snapshots_{jc,mw}__filtered_to_week_end` | Weekly loyalty history (incremental, `full_refresh=false`) |
| `int_loyalty_tiers_{jc,mw}__ranked_by_loyalty_id` | Weekly tier facts and coupon facts |
| `int_product_attributes_jc__unioned`, `int_product_attributes_mw__hashed` | Product dim, transaction facts, GA4 facts |
| `int_transaction_payments_{jc,mw}__aggregated_to_transactions` | Payment-method dim and transaction facts |
| `int_ga4_sessions__keyed`, `int_ga4_items__mapped_to_products` | GA4 facts |

## Stored procedure -> dbt model

| Stored procedure | Legacy output | dbt model(s) |
|---|---|---|
| Adhoc Customer | `RPT."Adhoc Customer"` | `dim_customer__jc` |
| Adhoc_Customer_MW | `RPT."Adhoc_Customer_MW"`, `"Customer - Store Preference MW ADHOC"` | `dim_customer__mw`, `dim_customer_store_preference__mw` |
| Adhoc_Transaction | `RPT."Adhoc_Transaction"` | `fct_transaction__jc` |
| Adhoc_Transaction_MW | Madewell adhoc transaction table | `fct_transaction__mw` |
| PASSPORT / MADEWELL LOYALTY TIER | `"PASSPORT LOYALTY TIER"` / `"MADEWELL LOYALTY TIER"` | `fct_transaction_loyalty_tier__jc` / `__mw` |
| mastercustomer_jc_snapshot_tier / mastercustomer_snapshot_mw_tier | `mastercustomer_*_tier`, `prd_*_customers_snapshot` | `fct_customer_weekly_loyalty_tier__jc` / `__mw` (+ `int_loyalty_snapshots_*`) |
| Customer - Snapshot_Loyalty_Tier | `RPT."Customer - Snapshot_Loyalty_Tier"` | `dim_loyalty_tier_snapshot` |
| PASSPORT / MADEWELL COUPON STATS AND USAGE | coupon stats tables | `fct_coupon_usage__jc` / `__mw` |
| GA4 | `fact GA4`, `Fact Agg - *`, `fact GA4 View Cart`, GA4 dims | `fct_ga4_*`, `dim_ga4_*` |
| GA CHANNEL | `RPT."GA CHANNEL"` | `dim_ga_channel` |
| DATE | `RPT.DATE` | `dim_marketing_date` |
| DIM PROMO | `RPT."DIM PROMO"` | `dim_promo` |
| mastercustomer_ids | `RPT.mastercustomer_ids` | `dim_master_customer_key` |
| Organization ADHOC | `"Organization ADHOC"` | `dim_organization` |
| Product | `RPT."Product"` | `dim_marketing_product` |
| Transaction - Attributes / Geography / JCC / Loyalty / Status Type | `RPT."Transaction - * Adhoc"` | `dim_transaction_attributes`, `_payment_method`, `_geography`, `_jccc`, `_loyalty`, `_status_type`, `_status_type_all`, `_status_type_brand` |

## Open items

1. **Names:** marts use snake_case model and column names; Power BI reads the legacy quoted names
   (e.g. `RPT."Adhoc Customer"."Gender"`). Either alias the marts or remap the semantic model.
2. **Seeding:** `dim_master_customer_key` and `int_loyalty_snapshots_*` are append/history models with
   `full_refresh=false`; seed them from the legacy tables (`CLONE`) before the first run so keys and history match.
3. **Coupon `organization_id`:** legacy used `"Id"` from `RPT."ORGANIZATION SUMMARY"` (no dbt producer); dbt uses
   the CDP organization id. Confirm they are the same values.
4. **`dim_customer_store_preference__jc`** has no legacy counterpart (the JC procedure never creates it); keep only if BI needs it.
5. **`stg_ds_dev_joan__zip_dma_cell`** reads a personal schema (`DS_DEV.JOAN`); replace with a seed or a shared table.
