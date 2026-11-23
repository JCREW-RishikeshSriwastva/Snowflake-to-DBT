# Marketing Mart - DBT Project Architecture

## Purpose

This document defines how the replacement for the 23 marketing stored procedures (`EDW_MARKETING_PRD.XFRM.USP_POPULATE_*`) is built **inside the existing `dbt-main` repository** (dbt project `jcrew`). It lives **under the EDW domain** (`models/edw/{staging,intermediate,marts,audits}/marketing`), following the ADR-0004 wholesale pattern, and **reuses the existing CDP staging** for J.Crew and Madewell. It covers the 27 model designs in this folder.

**References, in order of precedence**

1. **`dbt-main` repository**: its configuration (`dbt_project.yml`, `generate_*_name` macros, `selectors.yml`, pre-commit, CI), existing models, PR review standards (`.cursor/skills/pr_review/standards.md`) and ADR process (`docs/decisions/`).
2. **`best_practices.md`**: naming, layers, testing levels, documentation.
3. **DE-DBT Project Guide** (PDF): environments, medallion layers, control reports.

Where (2) or (3) differ from what the repository does, the repository wins ([section 13](#13-where-the-repository-differs-from-the-guides)).

Related: [README](README.md) · [Decision Log](decision-log.md) (D52–D65 cover repo alignment) · [Dependency Matrix](dependency-matrix.md) · [Shared Intermediate Logic](models/_shared_intermediate_logic.md)

---

## 1. Architecture Overview

### Layers

dbt-main uses **logical database names** that `macros/generate_database_name.sql` prefixes with the target (`prod` → `PROD_NORMALIZED`, `PROD_DATASTORE`, …).

```
 SOURCES (not owned by marketing)
 ┌──────────────────────────────────────────────────────────────────────────────────────┐
 │ CDP_PROD.RAW (CDP 2.0) · LOYALTY.JC_PRD / MW_PRD / JCCC_PRD · DS.PUBLIC                │
 │ SALESFORCE.SFC_CORE · CDP_JC.PUBLIC (CDP 1.0, supplements only)                        │
 └───────────────────────────────────────────┬──────────────────────────────────────────┘
                                             │ source()
 normalized → PROD_NORMALIZED                ▼
 ┌──────────────────────────────────────────────────────────────────────────────────────┐
 │ REUSED  models/staging/cdp/{jcrew,madewell}   STG_CDP   stg_cdp__{jc,fa,mw}_*           │
 │         (+ new loyalty / FA sendjobs models added in the same folders)                 │
 │ REUSED  models/edw/staging/{jccc,data_science,cdp_original}  (+ new tables there)      │
 │ NEW     models/edw/staging/marketing/salesforce   STG_SALESFORCE                           │
 │ NEW     seeds/marketing                       SEEDS_MARKETING                          │
 └───────────────────────────────────────────┬──────────────────────────────────────────┘
                                             │ ref()
 intermediate → PROD_INTERMEDIATE            ▼
 ┌──────────────────────────────────────────────────────────────────────────────────────┐
 │ models/edw/intermediate/marketing/{shared,jcrew,madewell,ga4} → PROD_INTERMEDIATE.MARKETING │
 │   int_*  (ephemeral by default; bridging + reused intermediates persisted as tables)   │
 └───────────────────────────────────────────┬──────────────────────────────────────────┘
 datastore → PROD_DATASTORE                  ▼
 ┌──────────────────────────────────────────────────────────────────────────────────────┐
 │ REUSED  CDP (jcrew_/madewell_cdp_master_customer) · GA4 (dim_session_jc, fact_*_jc)    │
 │         BI (dim_date_expanded, dim_location)                                           │
 │ models/edw/marts/marketing/jcrew     → MARKETING_JC   *__jc brand tables               │
 │ models/edw/marts/marketing/madewell  → MARKETING_MW   *__mw brand tables               │
 │ models/edw/marts/marketing/shared    → MARKETING      public union views, shared key   │
 │                                                       tables, dim_marketing_date       │
 │ models/edw/marts/marketing/ga4       → MARKETING      dim_ga4_*, fact_ga4_*            │
 │ models/edw/marts/marketing/reporting → MARKETING_RPT  legacy-named views for BI        │
 │ models/edw/audits/marketing          → AUDITS         ctrl_<legacy_table>              │
 └──────────────────────────────────────────────────────────────────────────────────────┘
 meta_data → PROD_META_DATA : dbt_artifacts, project evaluator, DBT_TEST_RESULTS
```

### Key Principles

| Principle | Application |
|---|---|
| **Marketing inside the EDW domain** (D65) | `models/edw/staging/marketing`, `models/edw/intermediate/marketing`, `models/edw/marts/marketing`, `models/edw/audits/marketing` — the ADR-0004 wholesale pattern (`edw/intermediate/wholesale`, `edw/marts/wholesale`). Inherits the `edw` tag and `Data_Engineering` group |
| **Reuse before build** (ADR-0004 decision tree, D63) | The existing CDP staging for J.Crew and Madewell, the master-customer marts, GA4 marts, calendar and location are `ref()`'d. Marketing staging exists only for a source nobody else owns (Salesforce) |
| **One staging folder per source** | Missing tables of an already-owned source (loyalty, FA sendjobs, JCCC, data_science) are added in that source's existing folder, not duplicated under marketing |
| **Bridge, don't rebuild** | `int_transactions_{jc,mw}__enriched` and `int_customers_{jc,mw}__enriched` rebuild the CDP 1.0 summary shape the legacy logic needs (section 3.2) |
| **Independent refresh** (D48) | J.Crew, Madewell and GA4 jobs build only their own tables; public views combine them |
| **Snake_case gold, legacy names only for BI** | Gold uses existing staging names (`customer_id`, `master_customer_id`, `store_id`, `sales_revenue`); quoted legacy names only in `MARKETING_RPT` |
| **Decisions are ADRs** | Logic-changing decisions become `docs/decisions/00xx-*.md` (section 12) |

### 1.1 Independent Refresh Pipelines (D48–D51)

```
              Marketing – Shared (daily, early): seeds/marketing, dim_marketing_date
                                │
      ┌─────────────────────────┼──────────────────────────────┐
      ▼                         ▼                              ▼
 Marketing – J.Crew        Marketing – Madewell            Marketing – GA4
 after CDP (jcrew) staging  after CDP (madewell) staging   after the existing edw GA4 build
 + master customer refresh  + master customer refresh            │
 refresh_scope=jc           refresh_scope=mw                     │
      │                         │                              │
      ├──► shared key tables in MARKETING (merge own rows, sequence IDs, D49) ◄──┤
      ▼                         ▼                              ▼
 MARKETING_JC *__jc        MARKETING_MW *__mw             MARKETING dim_ga4_* / fact_ga4_*
      └────────────┬────────────┘
                   ▼
 MARKETING  public views (UNION ALL / SELECT DISTINCT) ──► MARKETING_RPT legacy-named views ──► BI
```

| Public model (`MARKETING`) | Type | Madewell builds | J.Crew builds | GA4 builds |
|---|---|---|---|---|
| `fact_transaction` | view (`UNION ALL`) | `fact_transaction__mw` | `fact_transaction__jc` | — |
| `dim_customer`, `dim_customer_store_preference` | view | `…__mw` | `…__jc` | — |
| `fact_customer_weekly_loyalty_tier`, `fact_transaction_loyalty_tier`, `fact_coupon_usage` | view | `…__mw` | `…__jc` | — |
| `dim_marketing_product` | view | `dim_marketing_product__mw` | `dim_marketing_product__jc` (incl. GA4 items) | — |
| `dim_loyalty_tier_snapshot`, 6 `dim_transaction_*` | view (`SELECT DISTINCT`) | `…__mw` | `…__jc` | — |
| `dim_transaction_jccc` | view | (static MW row) | `dim_transaction_jccc__jc` | — |
| `dim_master_customer_key`, `dim_organization`, `dim_promo`, `dim_ga_channel` | **table** (shared keys) | merges MW rows | merges JC rows | — |
| `dim_ga4_*`, `fact_ga4_*` | table | — | — | ✓ |
| `dim_marketing_date` | table | Shared job | | |
| `marketing_refresh_status` | view | | | |

Heavy marts stay tables. Public views only `UNION ALL` pre-built tables with explicit columns, and stay valid when brand tables are replaced.

---

## 2. Environments (as implemented in dbt-main)

| Environment | How it is selected | Database | Schema |
|---|---|---|---|
| **Production** | dbt Cloud jobs, target `prod` | `PROD_<logical db>` | the folder's `+schema` (`MARKETING_JC`, `PROD_INTERMEDIATE.MARKETING`, …) |
| **Development** | `profiles.yml` from `profile_template.yml`, target `dev` | `DEV_<initials>` | `UNASSIGNED` for every model (`generate_schema_name_for_env` uses custom schemas only in prod) |
| **CI** | GitHub Actions `pre-commit-checks.yml` on PRs | `CI_DATABASE` | dbt-parse, docs-generate, dbt-checkpoint, `check_model_schemas.py` |
| **Deploy** | `deploy.yml` on merge to `main` | — | dbt Cloud *Deploy_Production_Whole_Project* |

- Every new folder under `models/edw/*/marketing` has a non-empty `+schema` (otherwise `check_model_schemas.py` fails the PR).
- In dev, every layer shares one schema, so model names are project-unique (brand suffixes and the `marketing` qualifier guarantee this).
- Develop with `--defer --state <prod>` so the reused CDP staging, master-customer, GA4 and calendar models resolve to production.

---

## 3. Sources and Staging (D63–D65)

### 3.1 Reuse Map

| Legacy input (CDP 1.0 / other) | Used in the marketing domain | Status |
|---|---|---|
| `TRANSACTIONSUMMARY` (header + item fields) | `stg_cdp__{jc,mw}_transaction_header` + `stg_cdp__{jc,mw}_transaction_item` → `int_transactions_{jc,mw}__enriched` | **Reused** staging + new bridging intermediate |
| `TRANSACTIONITEMMESSAGEXREF` | `stg_cdp__{jc,mw}_transaction_item_message_xref` | **Reused** |
| `TRANSACTIONPAYMENTMETHODXREF`, `PAYMENTMETHOD` | `stg_cdp__{jc,mw}_transaction_payment_method_xref`, `stg_cdp__payment_method` | **Reused** |
| `CUSTOMER`, `CUSTOMERSUMMARY` | `stg_cdp__{jc,mw}_customer_all` (+ `_customer_ds`) → `int_customers_{jc,mw}__enriched` | **Reused** + bridging intermediate |
| `MASTERCUSTOMER` | `jcrew_cdp_master_customer`, `madewell_cdp_master_customer` (`models/marts/cdp`) | **Reused** marts (D64: new key values) |
| `ADDRESS` | `stg_cdp__{jc,mw}_address`, `_customer_address_xref` | **Reused** |
| `ORGANIZATIONSUMMARY` | `stg_cdp__{jc,mw}_organization` (region, district, type, open/close dates) + `dim_location` | **Reused** |
| `PRODUCTSUMMARY`, `PRODUCTCATEGORYXREF` / `SUMMARY` | `stg_cdp__{jc,mw}_product`, `stg_cdp__{jc,mw}_product_category` | **Reused** |
| SFMC bounces / sendjobs | `stg_cdp__{jc,fa,mw}_event_bounce`, `stg_cdp__{jc,mw}_promo_sendjobs` | **Reused**; `stg_cdp__fa_promo_sendjobs` **new** in `staging/cdp/jcrew` |
| Loyalty customers / delete / merge | `stg_cdp__{jc,mw}_loyalty_customers` (**extend** columns), `_loyalty_delete`, `_customer_loyalty_merge` | Reused (V9) |
| Loyalty snapshot, events, coupons, trans rewards | **New** `stg_cdp__{jc,mw}_loyalty_customers_snapshot`, `_loyalty_events`, `_loyalty_coupons`, `stg_cdp__jc_loyalty_trans_rewards` in `staging/cdp/{jcrew,madewell}` (source `src_loyalty_*_prd` lives there) | New |
| `PRD_JCCC_IDENTITIES` | **New** `stg_jccc__identities` in `models/edw/staging/jccc` | New |
| TransUnion demos | **New** `stg_data_science__{jcfa,mw}_tu_demos` in `models/edw/staging/data_science` | New |
| `SALESFORCE.SFC_CORE.CONTACT` | **New** `stg_salesforce__contact` in `models/edw/staging/marketing/salesforce` | New (only marketing staging) |
| GA4 | `dim_session_jc`, `dim_item_jc`, `fact_event_jc`, `fact_item_event_jc`, `fact_session_jc`, `fact_item_transaction_jc`, `item_performance_jc` | **Reused** marts (D56) |
| Calendar (`"Dim Date"`, `"Date Exp"`, TIMESUMMARY) | `dim_date_expanded` → `dim_marketing_date` | **Reused** (D53) |
| ZIP → DMA | seed `zip_dma_cell` | New (D03) |

### 3.2 CDP 1.0 Attributes Not in the CDP 2.0 Staging

CDP 1.0 summary tables carry attributes computed by the CDP vendor. The bridging intermediates rebuild them. Each gap has one approach:
- **Reuse:** the attribute exists in the CDP 2.0 staging.
- **Derive:** dbt computes it, with a rule to confirm.
- **Supplement:** read from the existing CDP 1.0 staging (`stg_cdp_original_jc__*`). Madewell CDP 1.0 staging would be added only if needed.
- **Confirm:** owner decision needed.

| Attribute (legacy column) | CDP 2.0 staging | Approach |
|---|---|---|
| `MASTERCUSTOMERID` | via `customer_id` → `{brand}_cdp_master_customer` | **Reuse** (values differ from CDP 1.0, D64) |
| `BUYERIDENTIFICATION` | — | **Derive**: `Identified` when a master customer is found, else `Unidentified` (CDP 1.0 used `mastercustomerid = '-1'`) |
| `MASTERCUSTOMERTRANSACTIONSEQUENCE` | — | **Derive**: `ROW_NUMBER() OVER (PARTITION BY master_customer_id ORDER BY transaction_date, transaction_id)` |
| `C_STATUSTYPE*`, `C_STATUSTYPEBRAND*` (New / Continuing / Reactivated at transaction, FM, FQ, FY) | — | **Derive + Confirm**: New = first purchase (portfolio / brand); Reactivated = previous purchase older than the lapse window; Continuing = otherwise; period variants = status of the customer's first transaction in the period. The CDP 1.0 lapse window and rules must be confirmed with the CDP owner; reconcile against `stg_cdp_original_jc__transactionsummary` for J.Crew |
| `SUBTYPE`, `C_DEVICETYPE`, `C_DIRECTRETURNSTORE`, `C_BILLINGADDRESS`, measures | `transaction_item_sub_type`, `device_type`, `direct_return_store_id`, `billing_address`, `sales_revenue`, `quantity`, `cost_basis`, `discount`, `shipping_*`, `other_*` | **Reuse** (confirm sub-type values `Demand` / `Shipped`) |
| `C_FPMDITEM` | `full_price_mark_down_promo_label` | **Reuse** (map labels to F / P / M) |
| `C_LOYALTYFLAG`, `C_LOYALTYTIER`, points, offers, rewards | header columns | **Reuse** |
| `C_LASTTOUCHCHANNEL`, `C_SOURCE`, `C_INITIATIVE`, `C_CAMPAIGN` | `last_touch_channel`, `source`, `initiative`, `campaign` | **Reuse** |
| `C_PLCCFLAG`, `C_COBRANDFLAG` (transaction tender) | `private_label_card_label` + payment method xref | **Derive + Confirm** label → PLCC / co-brand mapping (D07) |
| Organization type / brand / level names | `store_type`, `brand`, `name`, region, district | **Reuse** (map `store_type` → Physical / Digital) |
| Customer DS segments, `DONOTMAIL` | `stg_cdp__*_customer_all` / `_customer_ds` | **Reuse** |
| `EMAILSTATUS`, `DONOTEMAIL`, `C_DONOTEMAILJC/FA` | SFMC contacts extract / unsubs | **Derive + Confirm** |
| `C_LOYALTYSIGNUPDATE`, signup channel, `C_REWARDDOLLARSAVAILABLE`, `C_LASTREDEMPTIONDATE` | loyalty customers (to extend) | **Extend** `stg_cdp__*_loyalty_customers` |
| `C_EMPLOYEEFLAG`, start / end dates | — (only `employee_id` on transactions) | **Supplement** (J.Crew: `stg_cdp_original_jc__customersummary`); Madewell **Confirm** |
| `C_PLCCFLAG` / `C_COBRANDFLAG` / sign-up / close dates / partner IDs (customer) | — | **Supplement** (CDP 1.0 J.Crew) or JCCC identities; **Confirm** |
| `C_SUSPECTFLAG` | — | **Supplement / Confirm** |
| `CLOSESTSTORE*`, `PRIMARYSTORE`, `C_PRIMARYPHYSICALSTORE*`, `PRIMARYORGANIZATION` | — | **Supplement** (J.Crew CDP 1.0) or **Derive + Confirm** (primary store = highest 12-month revenue store; closest = needs geocoding) |
| TransUnion demographics, SFMC opt-in | keyed by CDP 1.0 master customer / customer IDs | **Confirm** the key mapping to CDP 2.0 `customer_id` / `master_customer_id` |

**Supplement keys:** CDP 1.0 rows join to CDP 2.0 through the customer identifier both systems share (`customer_id` / `source_customer_id` / `bm_cust_nbr`); which one must be confirmed. Supplements are a bridge; the target is to retire them once CDP 2.0 provides the attributes.

---

## 4. Project Layout

```
dbt-main/
├── dbt_project.yml                      # + models.jcrew.marketing block, seeds, vars, evaluator exclusion
├── selectors.yml                        # + marketing selectors (non-default)
├── docs/decisions/                      # + ADR-0008 … 0020
├── macros/marketing/                    # subject folder (like macros/cdp, macros/martech), each macro documented in yml
│   ├── hash_key.sql  product_hash_key.sql  classify_marketing_channel.sql  loyalty_tier.sql
│   ├── status_type.sql                  # New / Continuing / Reactivated rules (section 3.2)
│   ├── store_preference_hash_key.sql  fiscal_window.sql  ga4_keys.sql  ga4_reload_window.sql
│   └── legacy_select.sql  backfill_loyalty_year_end.sql
├── models/
│   ├── staging/cdp/jcrew/               # REUSED; + stg_cdp__jc_loyalty_{customers_snapshot,events,coupons,trans_rewards},
│   │                                    #   stg_cdp__fa_promo_sendjobs; stg_cdp__jc_loyalty_customers extended
│   ├── staging/cdp/madewell/            # REUSED; + stg_cdp__mw_loyalty_{customers_snapshot,events,coupons}
│   └── edw/                             # existing EDW domain (tag edw, group Data_Engineering)
│       ├── staging/
│       │   ├── jccc/                    # existing; + stg_jccc__identities
│       │   ├── data_science/            # existing; + stg_data_science__{jcfa,mw}_tu_demos
│       │   └── marketing/               # NEW — marketing-only sources, one subfolder per source
│       │       └── salesforce/          # _src_salesforce.yml, stg_salesforce__contact.sql + yml
│       ├── intermediate/
│       │   ├── edw/  ga4/  wholesale/ … # existing
│       │   └── marketing/               # NEW → PROD_INTERMEDIATE.MARKETING
│       │       ├── shared/              # int_product_categories_*__ranked_primary, _int_marketing_docs.md
│       │       ├── jcrew/               # int_transactions_jc__enriched, int_customers_jc__enriched,
│       │       │                        # int_product_attributes_jc__unioned, int_loyalty_*_jc__*, …
│       │       ├── madewell/            # int_transactions_mw__enriched, int_customers_mw__enriched, …
│       │       └── ga4/                 # int_ga4_items__mapped_to_products, int_ga4_sessions__joined_to_transactions
│       ├── marts/
│       │   ├── edw/  ga4/  passthroughs/ …   # existing
│       │   └── marketing/               # NEW → PROD_DATASTORE.MARKETING*
│       │       ├── shared/              # dim_marketing_date, dim_master_customer_key, dim_organization, dim_promo,
│       │       │                        # dim_ga_channel, 15 public union views, marketing_refresh_status, _marketing_docs.md
│       │       ├── jcrew/               # *__jc brand tables → MARKETING_JC
│       │       ├── madewell/            # *__mw brand tables → MARKETING_MW
│       │       ├── ga4/                 # dim_ga4_*, fact_ga4_*
│       │       └── reporting/           # rpt_<legacy_table>.sql → "Adhoc_Transaction", … → MARKETING_RPT (D58)
│       └── audits/
│           └── marketing/               # NEW: ctrl_<legacy_table>.sql + _ctrl_*.yml; diagnostic_reports/diag_ctrl_*
├── seeds/marketing/                     # zip_dma_cell, seed_loyalty_tier, seed_welcome_series_emails,
│                                        # seed_email_campaign_initiative, seed_device_type
└── tests/marketing/                     # singular tests V1–V10
```

Every model has a sibling `_<model_name>.yml`. Doc blocks go in `_marketing_docs.md` (marts) and `_int_marketing_docs.md` (intermediate).

### 4.1 Model Inventory

| Layer | Count | Materialization | Prod location |
|---|---|---|---|
| Reused staging (CDP jcrew / madewell, edw) | ~30 | view | `PROD_NORMALIZED.STG_CDP`, `STG_CDP_ORIGINAL` (supplements) |
| New staging in owning folders | ~12 | view | `STG_CDP`, `STG_JCCC`, `STG_DATA_SCIENCE` |
| New marketing staging | 1 (`stg_salesforce__contact`) | view | `PROD_NORMALIZED.STG_SALESFORCE` |
| Reused marts | 11 (2 master customer, 7 GA4, `dim_date_expanded`, `dim_location`) | — | `PROD_DATASTORE.CDP`, `GA4`, `BI` |
| Marketing intermediate | 28 (incl. 4 bridging) | ephemeral (bridging + 4 others `table`) | `PROD_INTERMEDIATE.MARKETING` |
| Brand tables | ~31 | table | `MARKETING_JC` / `MARKETING_MW` |
| Shared tables + GA4 + date | 12 | table / incremental | `MARKETING` |
| Public views | 15 + `marketing_refresh_status` | view | `MARKETING` |
| Reporting views | 32 | view | `MARKETING_RPT` |
| Control reports | ~32 | view | `AUDITS` |

### 4.2 Materialization Overrides

| Model | Override | Reason |
|---|---|---|
| `int_transactions_{jc,mw}__enriched`, `int_customers_{jc,mw}__enriched` | `table` | Bridging layer read by almost every mart; status-type and sequence windows are expensive (repo `int_cdp__*` models use the same override) |
| `int_product_attributes_{jc__unioned,mw__hashed}`, `int_loyalty_enrollments_{jc,mw}__bot_flagged` | `table` | Reused by 2–6 models |
| `int_loyalty_snapshots_{jc,mw}__filtered_to_week_end` | `incremental` append, `full_refresh=false` | Persisted weekly history (D27) |
| `dim_master_customer_key`, `dim_organization`, `dim_promo`, `dim_ga_channel` | `incremental` merge, `full_refresh=false`, sequence IDs | Persisted cross-brand keys (D05, D49, D64) |
| Public views, `marketing_refresh_status`, `reporting/*` | `view` | D48, D58 |
| `fact_ga4_*` | `incremental` `delete+insert` on date key | D61 |
| `fact_transaction__{jc,mw}` | phase 2 `incremental` | D34 |

### 4.3 Model Lineage

```
stg_cdp__{jc,mw}_transaction_header/_item ─┐
{brand}_cdp_master_customer ────────────────┼─► int_transactions_{jc,mw}__enriched ─┐
stg_cdp__{jc,mw}_customer_all / _ds ─┐      │                                       │
loyalty, SFMC, JCCC, TU, CDP 1.0 supp ┴─────┴─► int_customers_{jc,mw}__enriched ────┤
stg_cdp__{jc,mw}_product / _category ──► int_product_* ──► dim_marketing_product__*  │
stg_cdp__*_loyalty_customers_snapshot ──► int_loyalty_snapshots_* ──► fact_customer_weekly_loyalty_tier__*
                                                                                     ▼
          dim_marketing_date, dim_master_customer_key, dim_organization, dim_promo, dim_ga_channel (shared)
                                                                                     ▼
          dim_customer__*, fact_transaction_loyalty_tier__*, fact_transaction__*, fact_coupon_usage__*, dim_transaction_*__*
existing GA4 marts ──► int_ga4_* ──► dim_ga4_*, fact_ga4_*
brand tables ──► public views (MARKETING) ──► reporting views (MARKETING_RPT) ──► BI
```

### 4.4 Snapshots

None in phase 1. Future SCD2 snapshots go in `snapshots/marketing` (`+schema: snapshots_marketing`), named per the repo regex `snapshot_<source>_<resource>`.

### 4.5 Reporting Layer (legacy names, D58)

- `models/edw/marts/marketing/reporting/` holds one view per legacy RPT table, with the exact legacy relation name and quoted column names, rendered by `legacy_select()` from `meta.legacy_name`. This follows the precedent of the `models/bi/marts/reporting` quoted-name views.
- Location: `PROD_DATASTORE.MARKETING_RPT`. BI repoints its database/schema from `EDW_MARKETING_PRD.RPT` at cut-over; names are unchanged.
- The folder sets `+quoting: {identifier: true}` (the project default is `false`).

---

## 5. `dbt_project.yml` Additions

Marketing is added **inside the existing `edw` block**, exactly as `wholesale` is (ADR-0004):

```yaml
vars:
  # … existing vars …
  marketing_fact_start_fiscal_year: 2024
  loyalty_snapshot_start_fiscal_year: 2024
  payment_method_start_date: '2024-01-01'
  bot_enrollment_threshold_jc: 0.8
  bot_enrollment_threshold_mw: 0.9
  channel_rule_cutover_date_id: 20230528
  legacy_loyalty_reward_cutoff: '20230803'
  customer_no_txn_signup_cutoff_jc: 20240202
  excluded_location_store_numbers: ['LBDI', 'LBDF', 'LBDM']
  ga4_reload_days: 5
  refresh_scope: all
  enable_marketing_control_reports: true
  exclude_paths_from_project: ['models/bi/', 'models/edw/legacy', 'models/edw/audits', 'models/utilities/',
                               'models/metadata/', 'models/edw/audits/marketing', 'models/edw/marts/marketing/reporting']

models:
  jcrew:
    edw:                                   # existing block: +tags "edw", +group Data_Engineering (inherited)
      staging:
        # … existing source folders …
        marketing:
          +tags: "marketing"
          salesforce:
            +schema: "stg_salesforce"

      intermediate:                        # existing: ephemeral, database "intermediate"
        # … edw, ga4, zebra_outbound …
        marketing:                         # like wholesale → PROD_INTERMEDIATE.MARKETING
          +schema: "marketing"
          +tags: "marketing"
          jcrew:    {+tags: "marketing_jc"}
          madewell: {+tags: "marketing_mw"}
          ga4:      {+tags: "marketing_ga4"}

      marts:                               # existing: table, database "datastore"
        # … edw, ga4, zebra_outbound, passthroughs …
        marketing:                         # → PROD_DATASTORE.MARKETING
          +schema: "marketing"
          +tags: "marketing"
          shared:
            +tags: "marketing_shared"
          jcrew:
            +schema: "marketing_jc"
            +tags: "marketing_jc"
            +access: private
          madewell:
            +schema: "marketing_mw"
            +tags: "marketing_mw"
            +access: private
          ga4:
            +tags: "marketing_ga4"
          reporting:
            +materialized: view
            +schema: "marketing_rpt"
            +quoting: {identifier: true}

      audits:                              # existing: view, datastore.audits
        marketing:
          +tags: "marketing"
          +enabled: "{{ var('enable_marketing_control_reports') }}"

seeds:
  jcrew:
    marketing:
      +schema: "seeds_marketing"
```

No new dbt group: everything inherits `Data_Engineering` from the `edw` block (PR standard I: no redundant `+group`).
New staging models added inside `models/staging/cdp/*` and `models/edw/staging/*` inherit those folders' existing config (`stg_cdp` with `cdp_jcrew` / `cdp_madewell` tags; `stg_jccc`; `stg_data_science`). Their source tables are declared in the existing source ymls (`_src_cdp.yml`, `_src_jccc.yml`, `_src_data_science.yml`).

**Access:** brand tables are `private` to the `Data_Engineering` group. Public views, shared key tables, GA4 marts and `dim_marketing_date` stay `protected`. Contracts are enabled on public views after the parallel run.

---

## 6. Naming Conventions (D57)

| Object | Convention | Examples |
|---|---|---|
| Reused staging | unchanged | `stg_cdp__jc_transaction_header`, `stg_cdp__mw_customer_all` |
| New staging | `stg_<source>__<entity>` (repo regex), placed with its source | `stg_cdp__mw_loyalty_events`, `stg_salesforce__contact` |
| Intermediate | `int_<entity>__<verb>` | `int_transactions_jc__enriched`, `int_customer_loyalty_signups_mw__deduplicated` |
| Dimensions / facts | `dim_*`, `fact_*`; brand tables `__jc` / `__mw` | `fact_transaction__mw` |
| Collisions | `marketing` qualifier | `dim_marketing_product`, `dim_marketing_date` |
| Reporting | `rpt_<legacy_table>.sql` + legacy `alias` | `rpt_adhoc_transaction` → `"Adhoc_Transaction"` |
| Control reports | `ctrl_<legacy_table>`, `diag_ctrl_<legacy_table>` | `ctrl_adhoc_transaction` |
| Columns | existing staging names first (`customer_id`, `master_customer_id`, `store_id`, `sales_revenue`, `loyalty_tier`); PR standard B suffixes and expansions | `demand_revenue`, `is_employee_at_transaction` |

---

## 7. Testing

- `data_tests:` keyword; pre-commit enforces ≥ 1 test per model; the project targets ≥ 2. Failures are stored in `PROD_META_DATA.DBT_TEST_RESULTS`.
- Installed packages are used as-is: `dbt_utils`, `metaplane/dbt_expectations`, `audit_helper`, `dbt_date`, `dbt_project_evaluator`, `dbt_artifacts`.
- Reused staging keeps its own tests. Marketing adds tests only where it depends on an assumption (e.g. `accepted_values` on `transaction_item_sub_type` for `Demand` / `Shipped`).

| Level | Tests |
|---|---|
| 1 | Grain uniqueness; `not_null` keys; `relationships` (incl. hash keys → junk dims); `expect_table_columns_to_contain_set` on public and reporting views |
| 2 | `accepted_values` (tiers, brands, status types); `expression_is_true` (allocated revenue = line revenue; status-type rules); regex on date keys / ZIP |
| 3 | Volume / anomaly monitoring (elementary) |
| Singular | V1–V10 in `tests/marketing/` |
| Bridging | `int_transactions_jc__enriched` vs `stg_cdp_original_jc__transactionsummary`: transaction coverage and revenue totals per day (J.Crew), status-type agreement rate |

### 7.1 Control Reports (D59, D64)

Repo pattern (`models/edw/audits/ctrl_store.sql`): `audit_helper.compare_queries` on legacy vs new queries, with `_ctrl_*.yml` tests and optional disabled `diag_ctrl_*` companions.

- **Transaction-grain reports** (`ctrl_adhoc_transaction`, `ctrl_adhoc_transaction_mw`, coupon, GA4) compare on `transaction_id` / item / promo, **not** on customer keys, because CDP 2.0 master-customer IDs differ (D64).
- **Customer-grain reports** (`ctrl_adhoc_customer`, loyalty tier) compare aggregate counts per tier / flag / week with a tolerance threshold in `_ctrl_*.yml`, plus a mapped key-level comparison where a legacy `mastercustomerid` maps 1:1 to a new master.
- Columns changed by an approved Δ decision are excluded or compared after re-applying the legacy formula, each with its decision ID in a comment.

---

## 8. Documentation and Code Quality

| Requirement | Repo mechanism |
|---|---|
| Sibling yml for every model / macro | dbt-checkpoint, PR standard A |
| Model and column descriptions; grain sentence | dbt-checkpoint, PR standard K |
| Naming | `check-model-name-contract` regexes |
| `+schema` on every folder | `check_model_schemas.py` |
| SQL style | sqlfluff, uppercase keywords, `GROUP BY ALL`, `UNION ALL` with explicit columns |
| Decision references | `meta.decision_records: [ADR-00xx]` |
| Legacy mapping | `meta.legacy_name` on gold columns used by reporting views |
| Lineage notes | Bridging-intermediate columns state "CDP 1.0 equivalent: `C_…`" in their descriptions |
| PII | `meta.pii: true` (D26) |

---

## 9. Orchestration

```yaml
# selectors.yml — additions (existing default selector unchanged)
  - name: marketing_shared
    definition:
      union:
        - {method: fqn, value: dim_marketing_date}
        - {method: path, value: seeds/marketing}
  - name: marketing_jc
    definition:
      union:
        - {method: path, value: models/edw/intermediate/marketing/jcrew}
        - {method: path, value: models/edw/marts/marketing/jcrew}
        - {method: path, value: models/edw/intermediate/marketing/shared}
        - {method: fqn, value: dim_master_customer_key}
        - {method: fqn, value: dim_organization}
        - {method: fqn, value: dim_promo}
        - {method: fqn, value: dim_ga_channel}
        - exclude: [{method: config.materialized, value: view}]
  - name: marketing_mw
    definition:   # same with madewell paths
  - name: marketing_ga4
    definition:
      union:
        - {method: path, value: models/edw/intermediate/marketing/ga4}
        - {method: path, value: models/edw/marts/marketing/ga4}
  - name: marketing_audits
    definition: {method: path, value: models/edw/audits/marketing}
```

| dbt Cloud job | Trigger | Command |
|---|---|---|
| Marketing – Shared | Daily, early | `dbt build --selector marketing_shared` |
| Marketing – J.Crew | After the CDP (jcrew) staging and master-customer marts refresh | `dbt build --selector marketing_jc --vars '{refresh_scope: jc}'` |
| Marketing – Madewell | After the CDP (madewell) staging and master-customer marts refresh | `dbt build --selector marketing_mw --vars '{refresh_scope: mw}'` |
| Marketing – GA4 | Chained after the job building `models/edw/marts/ga4` | `dbt build --selector marketing_ga4` |
| Deploy (existing) | Merge to `main` | Creates all views (public, reporting) |
| Marketing – Control reports | Parallel run only | `dbt build --selector marketing_audits` |

Reused staging and upstream marts are **not** rebuilt by marketing jobs. They are refreshed by their owning jobs (CDP / Personalization, EDW GA4, BI), and marketing jobs are triggered after them (job-completion triggers in dbt Cloud).

### Development Workflow

```bash
script/bootstrap                     # or the README Quickstart
cp env.sample .env && dbt deps && pre-commit install
dbt build --select +fact_transaction__jc --defer --state <prod-artifacts>   # → DEV_<initials>.UNASSIGNED
script/test --select "edw.marts.marketing.jcrew"
sqlfluff lint models/edw/intermediate/marketing models/edw/marts/marketing
```

PRs stay under ~800 changed lines and are squash-merged with a description of grain, materialization and column counts (section 14).

---

## 10. Security and Access

| Role / consumer | Access |
|---|---|
| `SERVICE_DBT` | Read sources and reused models; write `PROD_NORMALIZED.{STG_SALESFORCE, SEEDS_MARKETING}`, new tables in `STG_CDP` / `STG_JCCC` / `STG_DATA_SCIENCE`, `PROD_INTERMEDIATE.MARKETING`, `PROD_DATASTORE.{MARKETING*, AUDITS}`; `CREATE SEQUENCE` in `MARKETING` |
| BI tools | `PROD_DATASTORE.MARKETING_RPT` and `MARKETING` only |
| dbt group `Data_Engineering` (inherited from `edw`) | Owns `models/edw/*/marketing`; brand tables `private` |

---

## 11. Cut-over Sequence

| Step | Action |
|---|---|
| 1 | Merge the PR series; the Deploy job creates staging and view layers |
| 2 | Re-seed `dim_master_customer_key` on CDP 2.0 masters, keeping legacy keys where a 1:1 mapping exists (D64). Clone `DIM PROMO`, `GA CHANNEL`, `Organization ADHOC`, weekly loyalty history (D05). Create sequences (D49). Backfill loyalty year-end weeks (D28) |
| 3 | Run Shared → J.Crew → Madewell → GA4 jobs (GA4 marketing facts `--full-refresh`, D42) |
| 4 | Parallel run with control reports (section 7.1) |
| 5 | Sign-off: transaction measures reconciled; customer-level shifts from CDP 2.0 identity resolution **approved by the business** (D64); V1–V10 pass |
| 6 | Disable procedures; BI repoints to `PROD_DATASTORE.MARKETING_RPT` (D58) |
| 7 | Phase 2: incremental transaction facts, contracts, retire CDP 1.0 supplements as CDP 2.0 attributes become available |

---

## 12. Architecture Decision Records (proposed)

| ADR | Type | Covers | `meta.decision_records` on |
|---|---|---|---|
| 0008 Build marketing on the existing CDP 2.0 staging and identity resolution | Executive | D63, D64 | `int_transactions_*__enriched`, `int_customers_*__enriched`, `dim_master_customer_key` |
| 0009 Isolate marketing logic in `edw/*/marketing` folders and schemas (extends ADR-0004) | Conceptual | D65 | — (folder-level) |
| 0010 Independent brand pipelines with public union views | Conceptual | D48–D51 | public views, key tables |
| 0011 Legacy names through `MARKETING_RPT` reporting views | Technology | D58 | `reporting/*` |
| 0012 Fix legacy defects; reconcile in a parallel run | Conceptual | D01, D59 | audits |
| 0013 Customer status type rules (New / Continuing / Reactivated) | Implementation | §3.2 | `int_transactions_*__enriched.status_type*` |
| 0014 Promo measures allocated by their own column | Implementation | D31 | `fact_transaction__*` |
| 0015 Loyalty period windows from the calendar | Implementation | D28 | `fact_transaction_loyalty_tier__*` |
| 0016 One primary category per product | Implementation | D14, D15 | `int_product_categories_*__ranked_primary` |
| 0017 Employee status as of transaction date | Implementation | D08 | `fact_coupon_usage__*` |
| 0018 Customer dimension one row per master customer | Implementation | D23 | `dim_customer__*` |
| 0019 Organization channel / comp from derived values | Implementation | D09, D10 | `dim_organization` |
| 0020 GA4 geography key and reload window | Implementation | D40, D42, D61 | `dim_ga4_geography`, `fact_ga4_*` |

---

## 13. Where the Repository Differs from the Guides

| Topic | Guides | dbt-main | This design |
|---|---|---|---|
| Domain layout | `models/{staging,intermediate,marts}` | Top-level layers (`cdp`, `martech`) and domain folders (`edw`, `bi`, `metadata`); channel subfolders inside `edw` (ADR-0004 `wholesale`) | `edw/*/marketing` subfolders (D65) |
| Staging location | One folder per source | Same, inside the owning domain | Reuse owners' folders; marketing staging only for Salesforce |
| Dev schemas | `DBT_<developer>` | `DEV_<initials>.UNASSIGNED` | Repo |
| Properties files | Per folder | Per model | Repo |
| Mart naming | `<entity>` / `mrt_` | `dim_*` / `fact_*` | Repo |
| Minimum tests | 2 | 1 enforced | Enforced 1, target 2 |
| Control reports | Join + row-count threshold | `audit_helper.compare_queries` | Repo |
| Decisions | Decision log | `docs/decisions` ADRs | Both |

---

## 14. Delivery Plan (PR Series, ≤ ~800 lines each)

| PR | Content |
|---|---|
| 1 | `dbt_project.yml` (`edw.*.marketing` folders, seeds, vars), selectors, `macros/marketing`, `seeds/marketing` |
| 2 | New staging in owning folders: loyalty additions + extension, FA sendjobs, JCCC identities, TU demos; `models/edw/staging/marketing/salesforce` |
| 3–4 | Bridging intermediates `int_transactions_{jc,mw}__enriched`, `int_customers_{jc,mw}__enriched` + status-type macro + bridging tests |
| 5 | `dim_marketing_date`, shared key tables, `dim_organization` |
| 6 | Product, junk dimensions |
| 7–8 | Customer, loyalty tiers |
| 9–10 | Transaction facts + public views |
| 11 | Coupons |
| 12 | GA4 marketing models |
| 13 | Reporting views |
| 14 | Control reports, diag companions, ADRs 0008–0020 |

---

## 15. Items to Confirm

| Item | Assumption until confirmed |
|---|---|
| Marketing models stay in the `Data_Engineering` group (inherited from `edw`) | Yes (D65); a separate group only if marketing ownership moves to another team |
| CDP 2.0 customer-level shifts (different master customer IDs) are acceptable to the business | Required for sign-off (D64) |
| CDP 1.0 status-type, primary / closest store, employee, PLCC customer and suspect definitions (section 3.2) | Rebuilt or supplemented as listed; CDP owner to confirm |
| Identifier shared by CDP 1.0 and CDP 2.0 customers (`source_customer_id`, `bm_cust_nbr`, …) | To confirm before supplements are built |
| TU demographics and Salesforce contact keys map to CDP 2.0 IDs | To confirm |
| BI can repoint to `PROD_DATASTORE.MARKETING_RPT` | Yes (D58) |
| dbt Cloud jobs that refresh CDP staging / master customer and EDW GA4 (to chain marketing jobs after) | To identify |
