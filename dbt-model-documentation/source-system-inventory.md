# Marketing Source System Inventory

Every external table the marketing mart depends on, down to the table level. For each table this document records:
- which stored procedures and reports read it
- what dbt-main already covers
- where it lands in the new design
- who is responsible for it
- what monitoring it should get, and whether it should be brought into dbt

**Inputs:** the 23 stored procedures ([inventory](stored-procedure-inventory.md)), the client's *Reporting — Upstream Table Dependencies* (`Report Dependency.md`), and the `dbt-main` repository. Report-level lineage is in [report-lineage.md](report-lineage.md).

**Owner columns:** Owners are filled in only where they are known: the dbt owner from `models/groups.yml` in dbt-main, plus Joan and Jenna as named by the client. Every other owner is **TBD** and is to be completed with the client. No owner has been assumed.

---

## 1. Summary by Source System

| # | Source system | Snowflake location | Tables | Procedures | Reports | In dbt-main today | Target in new design |
|---|---|---|---:|---:|---:|---|---|
| S1 | CDP 1.0 — Madewell | `CDP.PUBLIC` | 13 | 17 | 14 | Source `cdp_original_mw` declares 7 tables; only 1 staged | Replaced by CDP 2.0 staging (D63); supplements only |
| S2 | CDP 1.0 — J.Crew / Factory | `CDP_JC.PUBLIC` | 13 | 19 | 14 | Source `cdp_original_jc` + 6 staging models | Replaced by CDP 2.0 staging (D63); J.Crew supplements |
| S3 | CDP 2.0 raw (SFMC feeds) | `CDP_PROD.RAW` | 6 | 4 | 3 | Source `src_cdp_raw` (freshness on `ingested_datetime`) + staging (5 of 6) | Reused staging; FA send jobs added |
| S4 | Loyalty — J.Crew (Passport) | `LOYALTY.JC_PRD` | 7 | 6 | 10 | Source `src_loyalty_jc_prd` (customers only) | Source extended; new staging (D63) |
| S5 | Loyalty — Madewell (Insider) | `LOYALTY.MW_PRD` | 6 | 5 | 10 | Source `src_loyalty_mw_prd` (customers only) | Source extended; new staging |
| S6 | Loyalty — JCCC credit card | `LOYALTY.JCCC_PRD` | 1 | 1 | 0 | Source `jccc` (other table only) | Table added; new staging |
| S7 | Salesforce | `SALESFORCE.SFC_CORE` | 1 | 2 | 2 | Not declared | New source in `edw/staging/marketing/salesforce` |
| S8 | TransUnion demographics (Data Science) | `DS.PUBLIC` | 2 | 2 | 2 | Source `data_science` (other tables only) | Tables added; new staging (PII) |
| S9 | GA4 | `PROD_DATASTORE.GA4` (built by dbt-main) | 7 | 3 | 1 | **dbt models** in `models/edw/marts/ga4` | `ref()` existing models (D56) |
| S10 | EDW reference (calendar, location) | `EDWPRD.RPT`, `EDW_MARKETING_PRD.ANALYTICS` | 4 | 5 | 0 | dbt equivalents exist (`dim_date_expanded`, `dim_location`) | Replaced by dbt models (D53) |
| S11 | Personal / dev schemas | `DS_DEV.JOAN`, `DS_DEV.PUBLIC` | 3 | 5 | 2 | Not declared | ZIP→DMA → governed (seed or source); archives retired (D03) |
| S12 | Unknown origin (RPT tables read but not built by any procedure) | `EDW_MARKETING_PRD.RPT` | 3 | 2 | 0 | — | Replaced by dbt models (D11, D30) |
| | **Total** | | **66** | | | | |

---

## 2. Ownership and Responsibility

### 2.1 Owner Register (to complete with the client)

| # | Source system | Business data owner | Ingestion / pipeline owner | dbt owner (dbt-main group) | Alert recipient |
|---|---|---|---|---|---|
| S1–S2 | CDP 1.0 | TBD | TBD (CDP vendor feed) | Data_Engineering (`cdp_original` staging) | TBD |
| S3 | CDP 2.0 raw / SFMC | TBD | TBD | Personalization (`models/staging/cdp`) | TBD |
| S4–S6 | Loyalty platform (Passport, Insider, JCCC) | TBD | TBD | Personalization (loyalty customers); Data_Engineering (`jccc`) | TBD |
| S7 | Salesforce | TBD | TBD | Data_Engineering (new, via `edw` marketing) | TBD |
| S8 | TransUnion demographics | **Jenna** (per client) | TBD | Data_Engineering (`edw/staging/data_science`) | TBD |
| S9 | GA4 | TBD | Data_Engineering (dbt-main GA4 build; raw `GOOGLE_ANALYTICS.RAW`) | Data_Engineering | TBD |
| S10 | EDW calendar / location | TBD | Business_Intelligence (dbt `dim_date_expanded`, `dim_location`) | Business_Intelligence | TBD |
| S11 | ZIP → DMA (`DS_DEV.JOAN.ZIP_DMA_CELL`) | **Joan** (per client) | Manual / personal schema | Data_Engineering (seed or source, once moved) | TBD |
| S12 | Unknown-origin RPT tables | TBD | TBD | — (retired by migration) | — |

dbt group owners come from `models/groups.yml`: Data_Engineering — Chirag Vira; Personalization — Phani Kumar Sureddi; Business_Intelligence — Tim Chodaczek.

### 2.2 Responsibility Matrix (RACI)

R = Responsible · A = Accountable · C = Consulted · I = Informed

| Activity | Source data owner | Ingestion owner | Data Engineering (dbt) | BI / report owner | Marketing analytics |
|---|---|---|---|---|---|
| Content correctness of source data | A | R | C | I | C |
| Load on schedule (SLA) | I | A/R | I | I | I |
| Announce schema / definition changes | A | R | I | I | I |
| Declare source, staging and tests in dbt | C | C | A/R | I | I |
| Respond to freshness / volume alerts | C | R | A | I | I |
| Triage data-quality test failures | C | R (source) | A/R (models) | I | C |
| Business rules in marts (decision log, ADRs) | C | — | R | C | A |
| Report validation and sign-off | — | — | C | R | A |

---

## 3. Table-Level Inventory

**Column guide**
- **Procs**: stored procedures that read the table (numbers from the [inventory](stored-procedure-inventory.md)).
- **Reports**: reports from `Report Dependency.md`. AQ Acquisition Report · FPC Full Price Customer · MB Mon Biz · PE Promotion Engagement · AR Acquisition and Retention · GC GA Channel · SI Store Insights · CSU Coupon Status and Usage · LCT Loyalty Customer by Tier · RA Reward Analysis · LTT Loyalty Transaction By Tier · PCU Promo Code Usage · AH Adhoc Reporting · AG Adhoc Reporting GA4.
- **dbt today**: existing source / staging in dbt-main.
- **New design**: the dbt model that replaces or reuses it.
- **Monitoring**: F freshness · V volume / row-count anomaly · S schema (expected columns) · K key uniqueness / not null · R referential / accepted values.

### S1 / S2 — CDP 1.0 (`CDP.PUBLIC` Madewell, `CDP_JC.PUBLIC` J.Crew + Factory)

| Table | Procs (MW / JC) | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `TRANSACTIONSUMMARY` | MW 5,6,8,10,11,15,18,20,22 / JC 5,6,8,9,10,11,14,19,21 | All 14 | JC staged (`stg_cdp_original_jc__transactionsummary`); MW declared only | `stg_cdp__{jc,mw}_transaction_header` / `_item` → `int_transactions_*__enriched`; JC CDP 1.0 used for reconciliation | F (`transactiontimestamp`), V, K | Declared; JC reconciliation only. Retire with CDP 1.0 |
| `CUSTOMERSUMMARY` | MW 2,5,6,18,20,22 / JC 2,5,6,17,19,21 | All 14 | JC staged; MW declared only | `stg_cdp__*_customer_all` → `int_customers_*__enriched`; JC supplements (employee, PLCC, store preference) | F, V, K | JC staging reused for supplements; MW staging only if a gap cannot be derived |
| `CUSTOMER` | MW 13,15,18,20 / JC 12,14,17,19,21 | — | Not declared | `stg_cdp__*_customer_all` | — | No (replaced) |
| `MASTERCUSTOMER` | MW 13,15,18,20 / JC 12,14,17,19,21 | AH, AG | Not declared | `jcrew_cdp_master_customer` / `madewell_cdp_master_customer` (D64) | — | No (replaced; customer keys change) |
| `ORGANIZATIONSUMMARY` | MW 3,7,18,20,22 / JC 3,7,17,18,19,21 | 12 (all except CSU, LCT) | JC staged; MW declared only | `stg_cdp__*_organization` + `dim_location` | F, K (`store_id`) | No (replaced) |
| `ADDRESS` | MW 7,20 / JC 7,19 | AH, AG | Not declared | `stg_cdp__*_address` | — | No (replaced) |
| `PRODUCTSUMMARY` | MW 20 / JC 4,19,23 | MB, PE, AR | JC staged; MW declared only | `stg_cdp__*_product` | — | No (replaced) |
| `PRODUCTCATEGORYSUMMARY` | MW 20 / JC 4,19,23 | MB, PE, AR | JC staged; MW declared only | `stg_cdp__*_product_category` | — | No (replaced) |
| `PRODUCTCATEGORYXREF` | MW 20 / JC 4,19,23 | — | JC staged; MW declared only | `stg_cdp__*_product_category` | — | No (replaced) |
| `TRANSACTIONITEMMESSAGEXREF` | MW 5,20 / JC 5,19 | PE, PCU | Not declared | `stg_cdp__*_transaction_item_message_xref` | — | No (replaced) |
| `TRANSACTIONPAYMENTMETHODXREF` | MW 8,20 / JC 8,19 | — | Not declared | `stg_cdp__*_transaction_payment_method_xref` | — | No (replaced) |
| `PAYMENTMETHOD` | MW 8,20 / JC 8,19 | — | Not declared | `stg_cdp__payment_method` (seed-based) | — | No (replaced) |
| `TIMESUMMARY` | MW 5,6,13,14,15,17,18,19,20,22,23 / JC 1,5,6,8,9,10,12,14,17,18,19,20,21,23 | — | Not declared | `dim_marketing_date` over `dim_date_expanded` (D53) | — | No (replaced) |

> CDP 1.0 monitoring is needed only while it remains a reconciliation and supplement source. Plan its retirement together with CDP 1.0 itself.

### S3 — CDP 2.0 raw / SFMC (`CDP_PROD.RAW`)

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `JC_BOUNCES` | 17, 19 | AQ, AH, AG | `stg_cdp__jc_event_bounce` | Reused | F (existing `ingested_datetime`), V | Already in dbt |
| `FA_BOUNCES` | 17, 19 | AQ, AH, AG | `stg_cdp__fa_event_bounce` | Reused | F, V | Already in dbt |
| `MW_BOUNCES` | 18, 20 | — (see report-lineage gaps) | `stg_cdp__mw_event_bounce` | Reused | F, V | Already in dbt |
| `JC_SENDJOBS` | 17, 19 | AQ, AH, AG | `stg_cdp__jc_promo_sendjobs` | Reused | F, K (`sendid`) | Already in dbt |
| `FA_SENDJOBS` | 17, 19 | AQ, AH, AG | **Not declared** | New `stg_cdp__fa_promo_sendjobs` | F, K | **Yes**: add to `src_cdp_raw` |
| `MW_SENDJOBS` | 18, 20 | — (see gaps) | `stg_cdp__mw_promo_sendjobs` | Reused | F, K | Already in dbt |

Plus the CDP 2.0 tables reused in place of S1/S2 (transaction header / item, customer, address, organization, product, xrefs). They are already monitored under `src_cdp_raw`.

### S4 — Loyalty J.Crew / Passport (`LOYALTY.JC_PRD`)

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `PRD_JC_CUSTOMERS` | 17, 19 | AQ, AH, AG | `stg_cdp__jc_loyalty_customers` (3 columns) | **Extend** staging (status, channel, brand, email, enrolled date) | F, K, R (`status`) | Yes: extend |
| `PRD_JC_DELETE` | 17, 19 | AQ, AH, AG | CDP-raw equivalent staged (`stg_cdp__jc_loyalty_delete`) | Reuse, subject to test V9 | F, V | Declare only if V9 fails |
| `PRD_JC_MERGE` | 17, 19 | AQ, AH, AG | CDP-raw equivalent staged | Reuse (V9) | F, V | Declare only if V9 fails |
| `PRD_JC_CUSTOMERS_SNAPSHOT` | 12, 14 | MB, AR, GC, SI, CSU, LCT | Not declared | New `stg_cdp__jc_loyalty_customers_snapshot` → weekly tier history | F (weekly, 8d / 10d), V, completeness of every week (V5) | **Yes** |
| `PRD_JC_EVENTS` | 19, 21 | CSU | Not declared | New `stg_cdp__jc_loyalty_events` | F, V, R (`type`) | **Yes** |
| `PRD_JC_COUPONS` | 21 | CSU, RA | Not declared | New `stg_cdp__jc_loyalty_coupons` | F, K (`code`), V | **Yes** |
| `T_LOY_TRANS_REWARDS` | 21, 22 | CSU | Not declared | New `stg_cdp__jc_loyalty_trans_rewards` (static legacy history, pre-Aug-2023) | S only (static) | **Yes**, or freeze as a static table |

### S5 — Loyalty Madewell / Insider (`LOYALTY.MW_PRD`)

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `PRD_MW_CUSTOMERS` | 18, 20 | AQ, AH, AG | `stg_cdp__mw_loyalty_customers` (3 columns) | Extend staging | F, K, R | Yes: extend |
| `PRD_MW_DELETE` | 18, 20 | — (gap) | CDP-raw equivalent staged | Reuse (V9) | F, V | Declare only if V9 fails |
| `PRD_MW_MERGE` | 18, 20 | — (gap) | CDP-raw equivalent staged | Reuse (V9) | F, V | Declare only if V9 fails |
| `PRD_MW_CUSTOMERS_SNAPSHOT` | 13, 15 | MB, AR, GC, SI, CSU, LCT (listed as `JC_PRD.PRD_MW_…`) | Not declared | New `stg_cdp__mw_loyalty_customers_snapshot` | F (weekly), V, V5 | **Yes** |
| `PRD_MW_EVENTS` | 20, 22 | CSU | Not declared | New `stg_cdp__mw_loyalty_events` | F, V, R | **Yes** |
| `PRD_MW_COUPONS` | 22 | RA | Not declared | New `stg_cdp__mw_loyalty_coupons` | F, K, V | **Yes** |

### S6 — Loyalty JCCC (`LOYALTY.JCCC_PRD`)

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `PRD_JCCC_IDENTITIES` | 21 | — (gap: CSU uses it) | Source `jccc` exists, table not declared | New `stg_jccc__identities` | F, K (`identity_type`, `identity_value`), R (`identity_type` in plcc / cob) | **Yes** |

### S7 — Salesforce (`SALESFORCE.SFC_CORE`)

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `CONTACT` | 17, 18 | AH, AG | Not declared (SFMC contacts extract exists, without the opt-in fields) | New source + `stg_salesforce__contact` (`edw/staging/marketing/salesforce`) | F (`*_optin_update_date_c`), K (`id`), R (opt-in booleans) | **Yes** |

### S8 — TransUnion Demographics (`DS.PUBLIC`) — owner: Jenna

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `JCFA_TU_DEMOS` | 17 | AH, AG | Source `data_science` exists; table not declared | New `stg_data_science__jcfa_tu_demos` | F (vendor refresh cadence, TBD), V, S, K (`mastercustomerid`), PII tags (D26) | **Yes**: declare as a source with freshness and schema tests; document the refresh process |
| `MW_TU_DEMOS` | 18 | — (gap) | Not declared | New `stg_data_science__mw_tu_demos` | Same | **Yes** |

**Opportunity:** these tables are keyed by CDP 1.0 `mastercustomerid`. Under CDP 2.0 (D64) the key mapping must be confirmed with Jenna. dbt-main already contains TransUnion identity-resolution shares (`stg_transunion_ire_share__{jc,mw}_manual_output`). Check with the Personalization team whether the demographics could arrive through the same governed share instead of a Data Science schema.

### S9 — GA4 (`PROD_DATASTORE.GA4`, built by dbt-main)

| Table (dbt model) | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `DIM_SESSION_JC` | 19, 23 | AG | dbt model (incremental) | `ref()` | Owned by the GA4 models' tests; marketing adds `relationships` from facts | Already in dbt |
| `DIM_ITEM_JC` | 4, 19, 23 | AG | dbt model | `ref()` | Same | Already in dbt |
| `FACT_EVENT_JC` | 23 | AG | dbt model (view) | `ref()` | Same | Already in dbt |
| `FACT_ITEM_EVENT_JC` | 23 | — (gap) | dbt model (incremental) | `ref()` | Same | Already in dbt |
| `FACT_SESSION_JC` | 23 | AG | dbt model (incremental) | `ref()` | Same | Already in dbt |
| `FACT_ITEM_TRANSACTION_JC` | 19, 23 | — (gap) | dbt model | `ref()` | Same | Already in dbt |
| `ITEM_PERFORMANCE_JC` | 23 | AG | dbt model | `ref()` | Same | Already in dbt |

Upstream raw: `GOOGLE_ANALYTICS.RAW` (`ANALYTICS_300533543__VIEW`) lands ~2 days after the event and keeps updating for 3 more days (`_src_ga4.yml`).

### S10 — EDW Reference

| Table | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|
| `EDW_MARKETING_PRD.ANALYTICS."Dim Date"` | 1 | — | `dim_date_expanded` (BI, audited vs `EDWPRD.DATA.DIM_DATE_EXP`) | `dim_marketing_date` (D53) | V10 control | No (replaced) |
| `EDW_MARKETING_PRD.ANALYTICS.TIMESUMMARY` | 5, 14, 15 | — | Same | Same | — | No (replaced) |
| `EDWPRD.RPT."Date Exp"` | 1 | — | `dim_date_expanded` | Same | — | No (replaced) |
| `EDWPRD.RPT."Location"` | 3 | — | `dim_location` (BI) | `dim_organization` enrichment | — | No (replaced) |

### S11 — Personal / Dev Schemas

| Table | Owner | Procs | Reports | dbt today | New design | Monitoring | Bring into dbt? |
|---|---|---|---|---|---|---|---|
| `DS_DEV.JOAN.ZIP_DMA_CELL` | **Joan** (per client) | 7, 19, 20 | AH, AG | Not declared | `seeds/marketing/zip_dma_cell` (D03) | K (`zip` unique, V4), row-count check on refresh | **Yes.** Static reference: a dbt **seed** under version control, so Joan updates it through a PR. If it changes often or is large: move it to a governed schema and declare it as a source with freshness |
| `DS_DEV.PUBLIC.TRANSACTIONSUMMARY_MW_20240308` | TBD | 5, 6 | — | Not declared | Not migrated (D03) | — | **No: retire** after cut-over (its rows are already in the persisted promo / channel keys) |
| `DS_DEV.PUBLIC.TRANSACTIONSUMMARY_JC_20240308` | TBD | 5, 6 | — | Not declared | Not migrated (D03) | — | **No: retire** |

### S12 — Unknown Origin (read by procedures, built by none)

| Table | Procs | New design | Action |
|---|---|---|---|
| `EDW_MARKETING_PRD.RPT.CUSTOMER_SNAPSHOT_TIER` | 22 | `fact_customer_weekly_loyalty_tier__mw` (D30) | Identify the pipeline and owner; compare (V7); retire |
| `EDW_MARKETING_PRD.RPT.CUSTOMER_JC_SNAPSHOT_TIER` | 21 | `fact_customer_weekly_loyalty_tier__jc` (D30) | Same |
| `EDW_MARKETING_PRD.RPT."ORGANIZATION SUMMARY"` | 21, 22 | `dim_organization` (D11) | Identify the pipeline and owner; compare (V6); retire |

---

## 4. Monitoring Opportunities

### 4.1 Recommended Monitoring by Source

| Priority | Source | What to add | Where | Why |
|---|---|---|---|---|
| 1 | S11 ZIP→DMA (Joan) | Seed under version control; unique ZIP; change-review by PR | `seeds/marketing` | Personal dev schema today: no backup, no change history, no access control |
| 1 | S8 TU demographics (Jenna) | Source declaration, freshness (cadence TBD), expected-columns schema test, row-count anomaly, PII meta | `edw/staging/data_science` | Vendor data feeding customer demographics; silent schema or volume changes are not detected today |
| 1 | S4 / S5 loyalty snapshots | Weekly freshness (8d warn / 10d error); test that every fiscal week-end has a snapshot (V5) | `staging/cdp` | Drives every loyalty-tier report (6 reports); a missed week silently shifts tiers |
| 2 | S4 / S5 loyalty events, coupons | Freshness, `code` uniqueness, accepted `type` values | `staging/cdp` | Coupon and reward reports (CSU, RA) |
| 2 | S7 Salesforce contact | Freshness, opt-in accepted values | `edw/staging/marketing/salesforce` | Opt-in flags feed marketability counts |
| 2 | S6 JCCC identities | Freshness, accepted `identity_type` | `edw/staging/jccc` | Cardholder flags on coupons |
| 3 | S3 FA send jobs | Add to the existing `src_cdp_raw` freshness | `staging/cdp` | Only SFMC feed not yet in dbt |
| 3 | S12 unknown-origin RPT tables | Identify owner, then retire | — | Undocumented dependencies |
| — | S1 / S2 CDP 1.0 | Freshness + volume while used for reconciliation / supplements | `edw/staging/cdp_original` | Temporary; retire with CDP 1.0 |
| — | S3 / S9 / S10 | Already monitored by their dbt owners | — | Marketing relies on the owners' tests; add `relationships` only |

### 4.2 Standard Monitoring Pattern (for every source brought into dbt)

| Check | dbt mechanism (packages already in dbt-main) | Severity |
|---|---|---|
| Freshness | `sources: … freshness: {warn_after, error_after}` with `loaded_at_field`. Use `freshness: null` when the cadence is unknown (PR standard H) | warn / error |
| Volume | elementary anomaly tests, or `dbt_expectations.expect_table_row_count_to_be_between` with a rolling baseline | warn |
| Schema | `dbt_expectations.expect_table_columns_to_contain_set` on staging | error |
| Keys | `unique` / `not_null` / `dbt_utils.unique_combination_of_columns` on the staging grain | error |
| Values | `accepted_values` on coded columns (tiers, flags, event types) | warn |
| Results | stored in `PROD_META_DATA.DBT_TEST_RESULTS`; run metadata via `dbt_artifacts` | — |

### 4.3 "Bring into dbt" Decisions

| Asset | Today | Recommendation | Owner action |
|---|---|---|---|
| ZIP→DMA (`DS_DEV.JOAN.ZIP_DMA_CELL`) | Personal dev schema, manual | **dbt seed** (`seeds/marketing/zip_dma_cell.csv`) | Joan: confirm the refresh process; future updates come through PRs |
| TU demographics (`DS.PUBLIC.*_TU_DEMOS`) | Data Science schema, process undocumented | **dbt source + staging** with freshness / schema / PII tests | Jenna: document the refresh cadence and the key mapping under CDP 2.0 |
| Loyalty snapshots, events, coupons, trans rewards | Read directly by procedures | **dbt sources + staging** | Loyalty platform owner: confirm SLAs and retention |
| JCCC identities, FA send jobs, Salesforce contact | Read directly by procedures | **dbt sources + staging** | Source owners: confirm SLAs |
| FY2023 archives in `DS_DEV.PUBLIC` | Dev schema | **Retire** after cut-over | Data Engineering |
| Unknown-origin RPT tables | Unknown pipeline | **Retire** (replaced by dbt) | Identify owner first |

---

## 5. Open Items

| # | Item | Needed from |
|---|---|---|
| 1 | Fill the owner register (section 2.1) for every source system | Client / Erik |
| 2 | Load SLAs and refresh cadence for each source (to set freshness thresholds) | Source / ingestion owners |
| 3 | TU demographics refresh process and key mapping to CDP 2.0 IDs | Jenna |
| 4 | ZIP→DMA refresh frequency (seed vs governed source) | Joan |
| 5 | Pipelines behind `RPT.CUSTOMER_SNAPSHOT_TIER`, `RPT.CUSTOMER_JC_SNAPSHOT_TIER`, `RPT."ORGANIZATION SUMMARY"` | Client |
| 6 | Report dependency gaps and naming issues ([report-lineage.md §4](report-lineage.md)) | Client / BI owners |
