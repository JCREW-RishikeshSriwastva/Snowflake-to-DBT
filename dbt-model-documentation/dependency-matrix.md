# Dependency Matrix

Relationships between source tables, stored procedures, target tables and proposed DBT models.
Procedure numbers refer to [stored-procedure-inventory.md](stored-procedure-inventory.md).

---

## 1. Procedure → Target → DBT Model

| # | Procedure | Target table | DBT model | Materialization |
|---|---|---|---|---|
| 1 | USP_POPULATE_DATE | `RPT.DATE` | `dim_marketing_date` | table |
| 2 | USP_POPULATE_MASTERCUSTOMER_IDS | `rpt.mastercustomer_ids` | `dim_master_customer_key` | incremental (append, no full refresh) |
| 3 | USP_POPULATE_ORGANIZATION_ADHOC | `RPT."Organization ADHOC"` | `dim_organization` | incremental (merge, keys kept) |
| 4 | USP_POPULATE_PRODUCT_ADHOC | `rpt."Product"` | `dim_marketing_product` | table |
| 5 | USP_POPULATE_PROMO_DIMENSION | `RPT."DIM PROMO"` | `dim_promo` | incremental (append) |
| 6 | USP_POPULATE_GA_CHANNEL | `RPT."GA CHANNEL"` | `dim_ga_channel` | incremental (append) |
| 7 | …_TRANSACTION_GEOGRAPHY_ADHOC | `"Transaction - Geography Adhoc"` | `dim_transaction_geography` | table |
| 8 | …_TRANSACTION_ATTRIBUTES_ADHOC | `"Transaction - Attributes  Adhoc"` | `dim_transaction_attributes` | table |
| 8 | …_TRANSACTION_ATTRIBUTES_ADHOC | `"Transaction - Payment Method"` | `dim_transaction_payment_method` | table |
| 9 | …_TRANSACTION_JCCC_ADHOC | `"Transaction - JCC Adhoc"` | `dim_transaction_jccc` | table |
| 10 | …_TRANSACTION_LOYALTY_ADHOC | `"Transaction - Loyalty Adhoc"` | `dim_transaction_loyalty` | table |
| 11 | …_TRANSACTION_STATUS_TYPE_FINAL_ADHOC | `"Transaction - Status Type"` | `dim_transaction_status_type` | table |
| 12 | USP_POPULATE_PASSPORT_CUSTOMER_TIER | `rpt.prd_jc_customers_snapshot` | `int_loyalty_snapshots_jc__filtered_to_week_end` | incremental (append) |
| 12 | USP_POPULATE_PASSPORT_CUSTOMER_TIER | `rpt.mastercustomer_jc_snapshot_tier` | `fact_customer_weekly_loyalty_tier__jc` | table |
| 13 | USP_POPULATE_MADEWELL_CUSTOMER_TIER | `rpt.prd_mw_customers_snapshot` | `int_loyalty_snapshots_mw__filtered_to_week_end` | incremental (append) |
| 13 | USP_POPULATE_MADEWELL_CUSTOMER_TIER | `rpt.mastercustomer_snapshot_tier` | `fact_customer_weekly_loyalty_tier__mw` | table |
| 14 | USP_POPULATE_PASSPORT_LOYALTY_TIER | `"PASSPORT LOYALTY TIER"` | `fact_transaction_loyalty_tier__jc` | table |
| 15 | USP_POPULATE_MADEWELL_LOYALTY_TIER | `"MADEWELL LOYALTY TIER"` | `fact_transaction_loyalty_tier__mw` | table |
| 16 | …_CUSTOMER_SNAPSHOT_LOYALTY_TIER_ADHOC | `"Customer - Snapshot_Loyalty_Tier"` | `dim_loyalty_tier_snapshot` | table |
| 17 | USP_POPULATE_ADHOC_CUSTOMER | `"Adhoc Customer"` | `dim_customer__jc` | table |
| 17 | USP_POPULATE_ADHOC_CUSTOMER | `"Customer - Store Preference ADHOC"` | `dim_customer_store_preference__jc` | table |
| 18 | USP_POPULATE_ADHOC_CUSTOMER_MW | `"Adhoc_Customer_MW"` | `dim_customer__mw` | table |
| 18 | USP_POPULATE_ADHOC_CUSTOMER_MW | `"Customer - Store Preference MW ADHOC"` | `dim_customer_store_preference__mw` | table |
| 19 | USP_POPULATE_TRANSACTIONSUMMARY_ADHOC | `"Adhoc_Transaction"` | `fact_transaction__jc` | table → incremental |
| 20 | USP_POPULATE_ADHOC_TRANSACTION_MW | `"Adhoc_Transaction_MW"` | `fact_transaction__mw` | table → incremental |
| 21 | …_PASSPORT_COUPON_STATS_AND_USAGE | `"PASSPORT COUPON STATS AND USAGE"` | `fact_coupon_usage__jc` | table |
| 22 | …_MADEWELL_COUPON_STATS_AND_USAGE | `"MADEWELL COUPON STATS AND USAGE"` | `fact_coupon_usage__mw` | table |
| 23 | USP_POPULATE_GA4 | `"fact GA4"` | `fact_ga4_session_item` | incremental (delete+insert by date) |
| 23 | USP_POPULATE_GA4 | `"Fact Agg - Marketing Channel"` | `fact_ga4_marketing_channel_daily` | incremental (delete+insert by date) |
| 23 | USP_POPULATE_GA4 | `"Fact Agg - Item Performance"` | `fact_ga4_item_performance_daily` | incremental (delete+insert by date) |
| 23 | USP_POPULATE_GA4 | `"fact GA4 View Cart"` | `fact_ga4_view_cart` | incremental (delete+insert by date) |
| 23 | USP_POPULATE_GA4 | `"Dim Geographic"` | `dim_ga4_geography` | table |
| 23 | USP_POPULATE_GA4 | `"Dim Channel"` | `dim_ga4_channel` | table |
| 23 | USP_POPULATE_GA4 | `"Dim Device"` | `dim_ga4_device` | table |
| — | *(new, D20)* | `"Transaction - Status_Type MW"` | `dim_transaction_status_type_brand` | table |

---

## 2. Source Tables × Procedures

`●` = read by the procedure. Columns = procedure numbers.

| Source table | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CDP.PUBLIC.TRANSACTIONSUMMARY | | | | | ● | ● | | ● | | ● | ● | | | | ● | | | ● | | ● | | ● | |
| CDP_JC.PUBLIC.TRANSACTIONSUMMARY | | | | | ● | ● | | ● | ● | ● | ● | | | ● | | | | | ● | | ● | | |
| CDP.PUBLIC.CUSTOMERSUMMARY | | ● | | | ● | ● | | | | | | | | | | | | ● | | ● | | ● | |
| CDP_JC.PUBLIC.CUSTOMERSUMMARY | | ● | | | ● | ● | | | | | | | | | | | ● | | ● | | ● | | |
| CDP.PUBLIC.CUSTOMER / MASTERCUSTOMER | | | | | | | | | | | | | ● | | ● | | | ● | | ● | | | |
| CDP_JC.PUBLIC.CUSTOMER / MASTERCUSTOMER | | | | | | | | | | | | ● | | ● | | | ● | | ● | | ● | | |
| CDP.PUBLIC.TIMESUMMARY | | | | | ● | ● | | | | | | | ● | ● | ● | | ● | ● | ● | ● | | ● | ● |
| CDP_JC.PUBLIC.TIMESUMMARY | ● | | | | ● | ● | | ● | ● | ● | | ● | | ● | | | ● | ● | ● | ● | ● | | ● |
| ANALYTICS.TIMESUMMARY / "Dim Date" | ● | | | | ● | | | | | | | | | ● | ● | | | | | | | | |
| EDWPRD.RPT."Date Exp" | ● | | | | | | | | | | | | | | | | | | | | | | |
| CDP*.TRANSACTIONITEMMESSAGEXREF | | | | | ● | | | | | | | | | | | | | | ● | ● | | | |
| CDP*.TRANSACTIONPAYMENTMETHODXREF / PAYMENTMETHOD | | | | | | | | ● | | | | | | | | | | | ● | ● | | | |
| CDP*.ORGANIZATIONSUMMARY | | | ● | | | | ● | | | | | | | | | | ● | ● | ● | ● | ● | ● | |
| CDP*.ADDRESS | | | | | | | ● | | | | | | | | | | | | ● | ● | | | |
| CDP*.PRODUCTSUMMARY / PRODUCTCATEGORY* | | | | ● | | | | | | | | | | | | | | | ● | ● | | | ● |
| EDWPRD.RPT."Location" | | | ● | | | | | | | | | | | | | | | | | | | | |
| DS_DEV.PUBLIC.TRANSACTIONSUMMARY_*_20240308 (not migrated, D03) | | | | | ● | ● | | | | | | | | | | | | | | | | | |
| DS_DEV.JOAN.ZIP_DMA_CELL (→ seed, D03) | | | | | | | ● | | | | | | | | | | | | ● | ● | | | |
| PROD_DATASTORE.GA4.DIM_ITEM_JC | | | | ● | | | | | | | | | | | | | | | ● | | | | ● |
| PROD_DATASTORE.GA4.DIM_SESSION_JC / FACT_ITEM_TRANSACTION_JC | | | | | | | | | | | | | | | | | | | ● | | | | ● |
| PROD_DATASTORE.GA4.FACT_EVENT_JC / FACT_ITEM_EVENT_JC / FACT_SESSION_JC / ITEM_PERFORMANCE_JC | | | | | | | | | | | | | | | | | | | | | | | ● |
| LOYALTY.*_PRD.PRD_*_CUSTOMERS_SNAPSHOT | | | | | | | | | | | | ● | ● | ● | ● | | | | | | | | |
| LOYALTY.*_PRD.PRD_*_CUSTOMERS / _DELETE / _MERGE | | | | | | | | | | | | | | | | | ● | ● | ● | ● | | | |
| LOYALTY.*_PRD.PRD_*_EVENTS | | | | | | | | | | | | | | | | | | | ● | ● | ● | ● | |
| LOYALTY.*_PRD.PRD_*_COUPONS | | | | | | | | | | | | | | | | | | | | | ● | ● | |
| LOYALTY.JC_PRD.T_LOY_TRANS_REWARDS | | | | | | | | | | | | | | | | | | | | | ● | ● | |
| LOYALTY.JCCC_PRD.PRD_JCCC_IDENTITIES | | | | | | | | | | | | | | | | | | | | | ● | | |
| SALESFORCE.SFC_CORE.CONTACT | | | | | | | | | | | | | | | | | ● | ● | | | | | |
| CDP_PROD.RAW.*_BOUNCES / *_SENDJOBS | | | | | | | | | | | | | | | | | ● | ● | ● | ● | | | |
| DS.PUBLIC.*_TU_DEMOS | | | | | | | | | | | | | | | | | ● | ● | | | | | |

---

## 3. RPT Table → RPT Table Dependencies (inter-procedure)

| Upstream RPT table | Produced by | Consumed by |
|---|---|---|
| `rpt.mastercustomer_ids` | #2 | #17, #18, #19, #20 |
| `RPT.DATE` | #1 | #14, #15 |
| `rpt.mastercustomer_jc_snapshot_tier` | #12 | #14 |
| `rpt.mastercustomer_snapshot_tier` | #13 | #15 |
| `rpt.prd_jc_customers_snapshot` | #12 | #12 (self) |
| `rpt.prd_mw_customers_snapshot` | #13 | #13 (self) |
| `RPT."PASSPORT LOYALTY TIER"` | #14 | #16, #19 |
| `RPT."MADEWELL LOYALTY TIER"` | #15 | #16, #20 |
| `RPT."GA CHANNEL"` | #6 | #19, #20 |
| `RPT."DIM PROMO"` | #5 | #19, #20 |
| `"Organization ADHOC"`, `"DIM PROMO"`, `"GA CHANNEL"`, `mastercustomer_ids` | #3, #5, #6, #2 | **self** (read previous version to preserve IDs) |
| `rpt."fact GA4"` | #23 | #23 (Item Performance reads it after reload) |
| `rpt.customer_snapshot_tier`, `rpt.customer_jc_snapshot_tier`, `RPT."ORGANIZATION SUMMARY"` | **not supplied** — replaced by `fact_customer_weekly_loyalty_tier` / `dim_organization` (D11, D30) | #21, #22 |

**Implied logical joins (hash keys, no SQL dependency):**
- `fact_transaction` ↔ `dim_marketing_product`, `dim_transaction_*`, `dim_loyalty_tier_snapshot`, `dim_customer_store_preference` (via `dim_customer`)
- `fact_transaction__jc` and all `fact_ga4_*` ↔ `dim_ga4_geography`, `dim_ga4_channel`, `dim_ga4_device` (`"geo id"`, `"channel id"`, `"device id"`)
- `fact_ga4_session_item`, `fact_ga4_item_performance_daily`, `fact_ga4_view_cart` ↔ `dim_marketing_product` (`MATERIAL_ID` = product hash)

---

## 4. DBT Model Lineage

```
                              ┌────────────── sources (CDP, CDP_JC, LOYALTY, SALESFORCE, SFMC, DS, GA4, EDW) ──────────────┐
                              ▼                                                                                            ▼
                         staging (stg_*)  ───────────────────────────────►  intermediate (int_*) + macros + seeds
                              │
 ┌────────────┬───────────────┼──────────────┬────────────────┬──────────────────────┐
 ▼            ▼               ▼              ▼                ▼                      ▼
dim_marketing_date  dim_master_    dim_promo      dim_ga_channel   dim_organization     int_loyalty_snapshots__filtered_to_week_end
 │        customer_key        │              │           dim_marketing_product                 │
 │            │               │              │           dim_transaction_*           ▼
 │            │               │              │           dim_customer_store_   fact_customer_weekly_loyalty_tier
 │            │               │              │             preference                │
 └────────────┼───────────────┼──────────────┼───────────────────────────────────────┤
              │               │              │                                       ▼
              │               │              │                          fact_transaction_loyalty_tier
              │               │              │                                 │            │
              ▼               ▼              ▼                                 ▼            ▼
         dim_customer ◄── fact_transaction ◄──┴─────────────────────────────────┘   dim_loyalty_tier_snapshot

 fact_customer_weekly_loyalty_tier + dim_organization + loyalty coupons/events ──► fact_coupon_usage

 GA4 (web analytics, JCFA)
 stg_ga4__* ──► dim_ga4_geography / dim_ga4_channel / dim_ga4_device   (keys also on fact_transaction__jc)
 stg_ga4__* + int_ga4_items__mapped_to_products ──► fact_ga4_session_item ──► fact_ga4_item_performance_daily
                                        ──► fact_ga4_view_cart
 stg_ga4__* ──► fact_ga4_marketing_channel_daily
```

---

## 5. Shared Tables & Logic Hotspots

| Shared item | Used by procedures | DBT treatment |
|---|---|---|
| CDP / CDP_JC `TRANSACTIONSUMMARY` | 12 procedures | One staging model per CDP |
| `TIMESUMMARY` (3 different copies) | 16 procedures | Replaced by `dim_marketing_date` everywhere (D02) |
| GA4 geo / channel / device hash keys | #19, #23 (6 copies) | `ga4_geo_key()`, `ga4_channel_key()`, `ga4_device_key()` macros |
| GA4 `DIM_ITEM_JC` → product hash | #19, #23 (3 copies) | `int_ga4_items__mapped_to_products` |
| Bot-enrollment / loyalty sign-up CTEs | #17, #18, #19, #20 | `int_loyalty_enrollments__bot_flagged`, `int_customer_loyalty_signups__deduplicated` |
| Channel classification CASE | #6, #19, #20 | `classify_marketing_channel()` macro |
| Product hash key + category | #4, #19, #20, #23 | `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` + `int_product_categories__ranked_primary` (D14, D15) |
| Junk-dimension hash keys | #7–#11, #16, #19, #20 | `hash_key()` macro |
| Loyalty reward events split | #19, #20, #21, #22 | `int_loyalty_reward_events__aggregated_to_orders` |
| Weekly tier roll-up logic | #12, #13, #14, #15 | Shared pattern parameterized by program |
| Tier → label / sort mappings | #10, #12–#18, #19–#22 | `seed_loyalty_tier` |
| "FY − 2" rolling window | #1, #5, #6, #14, #15 | `fiscal_year_start_id()` macro |

See [shared intermediate logic](models/_shared_intermediate_logic.md).
