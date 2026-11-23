# Shared Intermediate Models & Macros - DBT Design

## Overview

Several stored procedures copy the same logic verbatim. In DBT this logic should be built **once** as intermediate models or macros and referenced with `ref()`. This document lists those shared components; each model design links here instead of repeating them.

---

## Staging Conventions (reuse existing dbt-main staging, D63–D65)

The marketing models (`models/edw/{staging,intermediate,marts,audits}/marketing`, D65) build **no staging for sources another folder already owns**. It `ref()`s the existing models, and missing tables are added next to their source's existing staging (one folder per source). Full map: [Architecture §3](../architecture.md).

| Source system | Staging used | Status |
|---|---|---|
| CDP J.Crew / Factory (`CDP_PROD.RAW`) | `models/staging/cdp/jcrew`: `stg_cdp__jc_transaction_header`, `_transaction_item`, `_transaction_item_message_xref`, `_transaction_payment_method_xref`, `_customer_all`, `_customer_ds`, `_address`, `_customer_address_xref`, `_organization`, `_product`, `_product_category`, `_loyalty_customers`, `_loyalty_delete`, `_customer_loyalty_merge`, `stg_cdp__{jc,fa}_event_bounce`, `stg_cdp__jc_promo_sendjobs`, `stg_cdp__{jc,fa}_customer_sfmc_contacts_extract` / `_unsubs` | **Existing, reused** |
| CDP Madewell (`CDP_PROD.RAW`) | `models/staging/cdp/madewell`: same set with `stg_cdp__mw_*` | **Existing, reused** |
| Payment methods | `stg_cdp__payment_method` (seed-based) | Existing |
| Master customer (identity resolution) | `jcrew_cdp_master_customer`, `madewell_cdp_master_customer` (`models/marts/cdp`) | Existing marts, `ref()` (D64) |
| Loyalty snapshot / events / coupons / trans rewards (`LOYALTY.*_PRD`) | **New** `stg_cdp__{jc,mw}_loyalty_customers_snapshot`, `_loyalty_events`, `_loyalty_coupons`, `stg_cdp__jc_loyalty_trans_rewards` in `models/staging/cdp/{jcrew,madewell}` (source `src_loyalty_*_prd` already declared there); `stg_cdp__{jc,mw}_loyalty_customers` **extended** with status, channel, brand, email, enrolled date | New / extend |
| FA send jobs | **New** `stg_cdp__fa_promo_sendjobs` in `models/staging/cdp/jcrew` | New |
| JCCC identities | **New** `stg_jccc__identities` in `models/edw/staging/jccc` | New |
| TransUnion demographics (`DS.PUBLIC`) | **New** `stg_data_science__{jcfa,mw}_tu_demos` in `models/edw/staging/data_science` | New |
| Salesforce contact | **New** source + `stg_salesforce__contact` in `models/edw/staging/marketing/salesforce` (no other domain owns it) | New |
| CDP 1.0 supplements (attributes CDP 2.0 lacks, [architecture §3.2](../architecture.md)) | `stg_cdp_original_jc__customersummary` / `__transactionsummary` (existing, `models/edw/staging/cdp_original/jc`); Madewell equivalents new in `cdp_original/mw` **only if** the gap cannot be derived | Conditional |
| GA4 | `dim_session_jc`, `dim_item_jc`, `fact_event_jc`, `fact_item_event_jc`, `fact_session_jc`, `fact_item_transaction_jc`, `item_performance_jc` | Existing marts |
| Calendar / location | `dim_date_expanded`, `dim_location` | Existing marts |
| ZIP → DMA | seed `zip_dma_cell` (`seeds/marketing`) | New |

**Bridging intermediates.** `int_transactions_{jc,mw}__enriched` and `int_customers_{jc,mw}__enriched` (`models/edw/intermediate/marketing/{jcrew,madewell}`) rebuild the CDP 1.0 *TransactionSummary* / *CustomerSummary* shape from the reused staging. Every model design that refers to a "transaction summary" or "customer summary" column reads it from these two models.

Gold column names follow the existing staging names (`customer_id`, `master_customer_id`, `store_id`, `sales_revenue`, `loyalty_tier`). Legacy quoted names appear only in the `MARKETING_RPT` reporting views.

---
## Shared Intermediate Models

| Model | Replaces CTEs | Used by | Grain |
|---|---|---|---|
| `int_loyalty_enrollments_{jc,mw}__bot_flagged` | `loyalty_signups`, `*_welcome_bounces`, `enrollments`, `remove_duplicates`, `final_enrolled`, `bot_enrollment_week` | dim_customer, fact_transaction | 1 row per master customer (latest online enrollment) + bot-week flag |
| `int_transactions_{jc,mw}__enriched` | `TRANSACTIONSUMMARY` (CDP 1.0) | all transaction-based models | 1 row per transaction item (CDP 1.0 *TransactionSummary* shape, D63) |
| `int_customers_{jc,mw}__enriched` | `CUSTOMERSUMMARY` (CDP 1.0) | customer, coupons, loyalty | 1 row per master customer (D63, D64) |
| `int_customer_loyalty_signups_{jc,mw}__deduplicated` | `customer_summary` / `CUSTOMERSUMMARY` (UNION of online vs retail sign-up) | dim_customer, fact_transaction | 1 row per master customer (enforced, D23) |
| `int_customer_demographics_{jc,mw}__deduplicated` | `demographic` | dim_customer | 1 row per master customer (enforced, D23) |
| `int_sfmc_opt_ins_{jc,mw}__aggregated_to_customers` | `SFMC_OPT_IN` | dim_customer | 1 row per master customer |
| `int_transaction_lines_{jc,mw}__allocated_to_promos` | `promo_code` (allocation formulas fixed, D31) | fact_transaction | 1 row per item × promo message |
| `int_transaction_payments_{jc,mw}__aggregated_to_transactions` | `payment_list` / `payment_info` | fact_transaction, dim_transaction_payment_method | 1 row per transaction |
| `int_loyalty_reward_events_{jc,mw}__aggregated_to_orders` | `CTE_Rewards` / `ALL_REWARD` | fact_transaction, fact_coupon_usage | 1 row per order (× reward code for coupons) |
| `int_product_categories_{jc,mw}__ranked_primary` | `PRODUCTCATEGORYXREF` joins (one-to-many) | int_product_attributes_{jc,mw} | 1 row per product: category with most populated levels, tie → lowest ID (D14) |
| `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` | Product hash expressions in Product.sql, Adhoc_Transaction*, GA4.sql | dim_marketing_product, fact_transaction, fact_ga4_* | 1 row per source product / GA4 material with attributes and `product_hash` (D13, D15) |
| `int_ga4_items__mapped_to_products` | `dim_item` (GA4.sql, 2 copies) | fact_ga4_session_item, fact_ga4_view_cart | 1 row per GA4 material_id (view on int_product_attributes_{jc,mw}) |
| `int_ga4_sessions__joined_to_transactions` | `session_trans` | fact_transaction__jc | 1 row per transaction_id (deterministic, D35) |
| `int_loyalty_snapshots_{jc,mw}__filtered_to_week_end` | weekly insert into `rpt.prd_*_customers_snapshot` | fact_customer_weekly_loyalty_tier, fact_transaction_loyalty_tier | 1 row per loyalty ID per week |

**Materialization** (best_practices.md: intermediate = ephemeral by default). Persisted overrides, each with its reason documented in the model's `config()` ([Architecture §5.2](../architecture.md)):
- `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` and `int_loyalty_enrollments_{jc,mw}__bot_flagged`: `table` (expensive and reused)
- `int_loyalty_snapshots_{jc,mw}__filtered_to_week_end`: `incremental`, `full_refresh=false` (persisted history)

All others are `ephemeral`.

### Naming Mapping (`int_<entity>__<verb>`)

Intermediate models follow the best_practices.md pattern `int_<entity>__<verb>`, with the brand placed in the entity (`_jc` / `_mw`). Earlier drafts of these docs used `int_<domain>__<resource>__<brand>`:

| Earlier draft name | Standard name | Folder |
|---|---|---|
| `int_product__primary_category__{jc,mw}` | `int_product_categories_{jc,mw}__ranked_primary` | `intermediate/core` |
| `int_product__attributes` | `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` | `intermediate/core` |
| `int_loyalty__online_enrollments__{jc,mw}` | `int_loyalty_enrollments_{jc,mw}__bot_flagged` | `intermediate/customer` |
| `int_customer__loyalty_signup__{jc,mw}` | `int_transactions_{jc,mw}__enriched` | `TRANSACTIONSUMMARY` (CDP 1.0) | all transaction-based models | 1 row per transaction item (CDP 1.0 *TransactionSummary* shape, D63) |
| `int_customers_{jc,mw}__enriched` | `CUSTOMERSUMMARY` (CDP 1.0) | customer, coupons, loyalty | 1 row per master customer (D63, D64) |
| `int_customer_loyalty_signups_{jc,mw}__deduplicated` | `intermediate/customer` |
| `int_customer__demographics__{jc,mw}` | `int_customer_demographics_{jc,mw}__deduplicated` | `intermediate/customer` |
| `int_customer__sfmc_opt_in__{jc,mw}` | `int_sfmc_opt_ins_{jc,mw}__aggregated_to_customers` | `intermediate/customer` |
| `int_transaction__promo_allocation__{jc,mw}` | `int_transaction_lines_{jc,mw}__allocated_to_promos` | `intermediate/sales` |
| `int_transaction_payment_combination__{jc,mw}` | `int_transaction_payments_{jc,mw}__aggregated_to_transactions` | `intermediate/sales` |
| `int_loyalty_weekly_snapshot__{jc,mw}` | `int_loyalty_snapshots_{jc,mw}__filtered_to_week_end` | `intermediate/loyalty` |
| `int_loyalty_period_end_tier__{jc,mw}` | `int_loyalty_tiers_{jc,mw}__filtered_to_period_end` | `intermediate/loyalty` |
| `int_loyalty__reward_orders__{jc,mw}` | `int_loyalty_reward_events_{jc,mw}__aggregated_to_orders` | `intermediate/loyalty` |
| `int_loyalty__coupon_reward_events__{jc,mw}` | `int_loyalty_reward_events_{jc,mw}__split_to_codes` | `intermediate/loyalty` |
| `int_transaction__demand_by_order__{jc,mw}` | `int_demand_transactions_{jc,mw}__aggregated_to_orders` | `intermediate/loyalty` |
| `int_customer__jccc_cardholder_map` | `int_jccc_identities__mapped_to_customers` | `intermediate/loyalty` |
| `int_ga4__item_product_key` | `int_ga4_items__mapped_to_products` | `intermediate/web_analytics` |
| `int_ga4__session_transaction__jc` | `int_ga4_sessions__joined_to_transactions` | `intermediate/web_analytics` |

---

## Shared Macros

| Macro | Purpose | Used by |
|---|---|---|
| `hash_key(columns, suffix='|')` | `ABS(TO_NUMBER(HASH(IFNULL(TO_VARCHAR(c),'') || '|' …)))` — the key convention for all junk dimensions | All `dim_transaction_*`, dim_loyalty_tier_snapshot, dim_marketing_product, fact_transaction |
| `product_hash_key(product_alias, category_alias, style_fallback)` | 18-attribute product hash | dim_marketing_product, fact_transaction, fact_ga4_* |
| `classify_marketing_channel(date_id)` | Channel / Channel Type / Sub Type / Initiative CASE logic | dim_ga_channel, fact_transaction |
| `loyalty_tier_label(col, program)` / `loyalty_tier_sort(col, program, scheme)` | Tier normalization and the several sort schemes | dim_transaction_loyalty, loyalty tier models, dim_customer, dim_loyalty_tier_snapshot |
| `fiscal_year_start_id(years_back)`, `last_completed_week_end_id()`, `fiscal_year_end_date(years_ahead)`, `fiscal_period_end_dates(grain)` | Rolling windows and period ends, all read from `dim_marketing_date` (D02, D28) | dim_marketing_date, dim_promo, dim_ga_channel, fact_transaction_loyalty_tier, fact_transaction |
| `ga4_geo_key()`, `ga4_channel_key()`, `ga4_device_key()` | GA4 session dimension keys (geo key separator-safe, D42) | dim_ga4_*, fact_ga4_*, fact_transaction__jc |
| `ga4_reload_start_date_id()` / `ga4_reload_end_date_id()` | Bounded window: last `var('ga4_reload_days', 5)` days through yesterday, matching GA4's documented late arrival (D40, D61) | fact_ga4_* |
| `backfill_loyalty_year_end()` (run-operation) | One-off: load fiscal-year-end weeks missing from the cloned weekly history (D28) | cut-over only |
| `store_preference_hash_key(brand)` | MD5 store-preference key | dim_customer, dim_customer_store_preference |

---

## Staging Normalizations

| Staging model | Added column | Logic | Decision |
|---|---|---|---|
| `int_transactions_jc__enriched` | `is_plcc_tender`, `is_cobrand_tender` | `'Y'` or numeric codes (1/3, 1) → TRUE | D07 |
| `stg_cdp__{jc,mw}_address`, `__organizationsummary`, seed `zip_dma_cell` | `zip5` | `LEFT(TRIM(zip), 5)` | D21 |

---

## Seeds

| Seed | Content | Replaces |
|---|---|---|
| `seed_loyalty_tier` | program, raw pattern, tier, sub tier, one column per sort scheme (week/month code, LW sort, transaction-dimension sort) | Tier CASE statements in 8 procedures (existing numbers kept, D29) |
| `seed_welcome_series_emails` | brand, emailname | Hardcoded welcome email lists |
| `seed_email_campaign_initiative` | campaign, initiative | Email campaign lists in channel classification |
| `zip_dma_cell` | zip, dma | `DS_DEV.JOAN.ZIP_DMA_CELL` |
| `seed_device_type` | code, label | Device type CASE |

---

## Project Variables

```yaml
vars:
  marketing_fact_start_fiscal_year: 2024
  loyalty_snapshot_start_fiscal_year: 2024
  payment_method_start_date: '2024-01-01'
  bot_enrollment_threshold_jc: 0.8
  bot_enrollment_threshold_mw: 0.9
  channel_rule_cutover_date_id: 20230528
  legacy_loyalty_reward_cutoff: '20230803'
  excluded_location_store_numbers: ['LBDI', 'LBDF', 'LBDM']   # D12
  customer_no_txn_signup_cutoff_jc: 20240202                 # fact_transaction Part 2
```
