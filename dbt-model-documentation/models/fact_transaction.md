# Transaction Fact - DBT Model Design

## Overview

This document outlines the approach to building the `fact_transaction` models in DBT, replacing:

| Procedure | Brand / CDP | Target |
|---|---|---|
| `USP_POPULATE_TRANSACTIONSUMMARY_ADHOC` (file `Adhoc_Transaction.sql`) | J.Crew + Factory / `CDP_JC` | `RPT."Adhoc_Transaction"` |
| `USP_POPULATE_ADHOC_TRANSACTION_MW` (file `Adhoc_Transaction_MW.sql`) | Madewell / `CDP` | `RPT."Adhoc_Transaction_MW"` |

This is the central marketing fact. It holds transaction line measures (revenue, units, cost, discounts, loyalty points) allocated across promotions, with foreign keys to every marketing dimension, plus "customer-only" rows for new loyalty members with no transactions.

### Granularity

Target grain: 1 row per **transaction × product attribute set × promotion message** (FY2024 onward), plus 1 row per new loyalty member without transactions.

### Purpose

- **Sales Measures:** Revenue, units, cost basis, discount, shipping, loyalty points
- **Promotion Attribution:** Measures split evenly across promo messages on a line
- **Marketing Attribution:** Last-touch channel key, GA4 session keys (JCFA)
- **Customer Context:** Loyalty tier at purchase, employee at purchase, sign-up info, new-member rows

---

## Model Architecture

```
Staging Layer
int_transactions_{jc,mw}__enriched, __transactionitemmessagexref, __transactionpaymentmethodxref
stg_cdp__{jc,mw}_product, __productcategoryxref, __productcategorysummary
stg_cdp__{jc,mw}_organization, __address
dim_marketing_date (D02)
stg_cdp__{jc,mw}_loyalty_events
dim_session_jc, fact_item_transaction_jc, dim_item_jc   (JCFA only)
seed: zip_dma_cell
    ↓
Intermediate
int_transaction_lines_{jc,mw}__allocated_to_promos
int_transaction_payments_{jc,mw}__aggregated_to_transactions
int_loyalty_reward_events_{jc,mw}__aggregated_to_orders
int_ga4_sessions__joined_to_transactions
int_customer_loyalty_signups_{jc,mw}__deduplicated       (shared with dim_customer)
macros: classify_marketing_channel(), product_hash_key(), hash_key()
    ↓
Dimensions / lookups
dim_master_customer_key, dim_promo, dim_ga_channel, fact_transaction_loyalty_tier__{jc,mw}
    ↓
fact_transaction__jc  (alias: RPT."Adhoc_Transaction")
fact_transaction__mw    (alias: RPT."Adhoc_Transaction_MW")
```

---

## Fact Model

### fact_transaction__jc.sql / fact_transaction__mw.sql

#### Purpose
Transaction-line fact with conformed keys for BI star-schema reporting.

#### Granularity
- **Part 1 (transactions):** `GROUP BY ALL` over promo code, transaction, product hash, price type, customer, all hash keys and channel attributes, FY2024+.
- **Part 2 (customer-only):** one row per master customer whose loyalty sign-up is in FY2024+ (JCFA: sign-up ID ≥ `20240202`) and who has no FY2024+ transactions. All measures NULL.
- No single natural key; proposed surrogate `transaction_line_key` = `generate_surrogate_key([transaction id, product id, promo code, master customer key])` — unique once category fan-out is removed (D14).

#### Source Tables & Join Logic

```sql
-- JCFA (MW is equivalent with CDP tables and noted differences)
FROM int_customer_loyalty_signups_jc__deduplicated C                      -- customer attributes
JOIN transactions T            ON T.mastercustomerid = C.mastercustomerid      -- FY >= 2024, before today
JOIN {{ ref('dim_master_customer_key') }} ids
                               ON T.mastercustomerid = ids.mastercustomerid AND ids."Source" = 2
JOIN int_transaction_lines_jc__allocated_to_promos PCD
                               ON T.sourcetransactionitemnumber = PCD.sourcetransactionitemnumber
LEFT JOIN int_transaction_payments_jc__aggregated_to_transactions pay ON pay.transactionid = T.transactionid
LEFT JOIN int_loyalty_reward_events_jc__aggregated_to_orders R            ON R.order_id = T.transactionid
LEFT JOIN int_ga4_sessions__joined_to_transactions ST         ON T.transactionid = ST.transaction_id   -- JCFA only
LEFT JOIN {{ ref('dim_marketing_date') }} TS                    ON TS."Date" = TO_DATE(T.transactiontimestamp)   -- D02
LEFT JOIN {{ ref('fact_transaction_loyalty_tier__jc') }} CSU
       ON T.mastercustomerid = CSU."MasterCustomer ID" AND TS.id = CSU."Date Key"
      AND CSU."MasterCustomer Transaction Sequence" = T.mastercustomertransactionsequence
LEFT JOIN {{ ref('int_product_attributes_jc__unioned') }} P  ON P.product_id = T.productid   -- MW: int_product_attributes_mw__hashed (D14/D15/D50)
LEFT JOIN organizationsummary OS ON OS.id = T.organizationid
LEFT JOIN address a2 ON T.c_billingaddress = a2.sourceaddressnumber
LEFT JOIN zip_dma_cell l2 ON CASE WHEN a2.country = 'US' THEN a2.zip END = l2.zip
-- then
LEFT JOIN {{ ref('dim_ga_channel') }} GA ON all 7 channel attributes
LEFT JOIN {{ ref('dim_promo') }} DP      ON DP.messageid = T."Promo Code"
LEFT JOIN customer_signup_range M        ON M."Master Customer Key" = T."Master Customer Key"
```

#### Fields Included

**Keys & Foreign Keys:**

| Column | Source | Logic | Type | FK to |
|---|---|---|---|---|
| `"Promo Id"` | DIM PROMO.ID | `COALESCE(DP.ID, 0)` on MESSAGEID (D16) | NUMBER | `dim_promo` |
| `"Loyalty Key"` | MASTERCUSTOMERID, TRANSACTIONDATE | `MD5(mastercustomerid || transactiondate)` | VARCHAR | — |
| `"Transaction Date"` | TRANSACTIONDATE | `TO_NUMBER(TO_CHAR(…,'YYYYMMDD'))` | NUMBER | `dim_marketing_date."Id"` |
| `"Organization ID"` | ORGANIZATIONID | Passthrough | VARCHAR | `dim_organization."Id"` |
| `"Product ID"` | Product attributes | `product_hash_key()` (JCFA uses GA4 style fallback) | NUMBER | `dim_marketing_product."ID"` |
| `"Transaction ID"` | TRANSACTIONID | Passthrough | VARCHAR | — |
| `"Master Customer Key"` | mastercustomer_ids."Customer Id" | Lookup | INT | `dim_customer.MASTERCUSTOMERKEY` |
| `"Channel Key"` | GA CHANNEL.ID | `IFNULL(GA.ID, 0)` | NUMBER | `dim_ga_channel` |
| `"Hash Key - Status Type"` | JCFA: jc/jc/fa status; MW: C_STATUSTYPE* | `hash_key()` | NUMBER | `dim_transaction_status_type` (MW) / `dim_transaction_status_type_brand` (JCFA, D20) |
| `"Hash Key - Status Type Brand"`, `"… All"` (JCFA) | C_STATUSTYPEBRAND*, C_STATUSTYPE* | `hash_key()` | NUMBER | `dim_transaction_status_type` |
| `"HASHKEY_StatusType MW"` (MW) | `'MW'`, C_STATUSTYPE | `hash_key()` | NUMBER | `dim_transaction_status_type_brand` (D20) |
| `"Hash Key - JCC"` (JCFA) | C_COBRANDFLAG, C_PLCCFLAG | `hash_key()` | NUMBER | `dim_transaction_jccc` |
| `"Hash Key - Loyalty"` | 9 loyalty columns (+ `'MW'`) | `hash_key()` | NUMBER | `dim_transaction_loyalty` |
| `"Hash Key - Transaction Attributes"` | SUBTYPE, C_DIRECTRETURNSTORE, C_DEVICETYPE | `hash_key()` | NUMBER | `dim_transaction_attributes` |
| `"Hash Key - Loyalty Tier"` | Tier codes from loyalty tier model | `hash_key()` of numeric codes | NUMBER | `dim_loyalty_tier_snapshot` |
| `"Hash Key - Payment"` | Payment combination | `ABS(HASH(IFNULL(list,'')))` | NUMBER | `dim_transaction_payment_method` |
| `"Hash Key - Geography"` | Billing ZIP (US) or store ZIP | `ABS(HASH(IFNULL(COALESCE(l2.zip, physical store zip),'')))` | NUMBER | `dim_transaction_geography` |
| `"geo id"`, `"channel id"`, `"device id"` (JCFA) | GA4 DIM_SESSION_JC | `ga4_geo_key()`, `ga4_channel_key()`, `ga4_device_key()` | NUMBER | `dim_ga4_geography`, `dim_ga4_channel`, `dim_ga4_device` |
| `SOURCETRANSACTIONITEMNUMBER` (MW) | — | Always NULL | — | — |

**Measures (promo-allocated: line value ÷ number of promo messages on the line):**

| Column | Source | Type |
|---|---|---|
| `"Sale Revenue"` | SALEREVENUE | NUMBER |
| `"Other Revenue"` | OTHERREVENUE | NUMBER |
| `"Discount"` | DISCOUNT | NUMBER |
| `"Other Cost"` | OTHERCOST | NUMBER |
| `"Shipping Cost"` | SHIPPINGCOST | NUMBER |
| `"Quantity"` | QUANTITY | NUMBER |
| `"Cost Basis"` | COSTBASIS | NUMBER |
| `"Loyalty Points Redeemed"` | C_LOYALTYPOINTSREDEEMED | NUMBER |
| `"Loyalty Points Earned"` | C_LOYALTYPOINTSEARNED | NUMBER |
| `"Shipping Revenue"` | SHIPPINGREVENUE | NUMBER |

Allocation divides each measure by its own column (D31; legacy used wrong columns for Other Revenue, Discount, Loyalty Points and Shipping Revenue).

**Measures (unallocated "Promo" totals, `SUM(line value)`):** `"Promo Sale Revenue"`, `"Promo Other Cost"`, `"Promo Shipping Cost"`, `"Promo Quantity"`, `"Promo Cost Basis"`; MW also `"Promo Other Revenue"`, `"Promo Discount"`, `"Promo Loyalty Points Redeemed"`, `"Promo Loyalty Points Earned"`.

**Attributes & Flags:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"Price Type"` | C_FPMDITEM | F Full Price, P Promotion, M Markdown | VARCHAR |
| `"Reward Flag"` | PRD_*_EVENTS | Order has a purchase reward code → Reward, else No Reward | VARCHAR |
| `"Employee Status at Transaction"` | C_EMPLOYEEFLAG, start/end dates | Employee on transaction date → 1 | NUMBER |
| `buyer_flag` | BUYERIDENTIFICATION | Identified → 1 | NUMBER |
| `loyaltysignupdate` | Loyalty sign-up (bot-filtered) | YYYYMMDD | NUMBER/VARCHAR |
| `min_loyalty_signup_date`, `max_loyalty_signup_date` | CUSTOMER.C_LOYALTYSIGNUPDATE per master | MIN / MAX | NUMBER |
| `C_Loyaltyflag` | C_LOYALTYFLAG | `MAX(flag not null) OVER (PARTITION BY "Transaction ID")` | NUMBER |
| `"Loyalty Signup Channel"` | Sign-up channel | JCFA Direct 1 / Retail 2; MW ECOMM 1 / POS 2 | NUMBER |
| `"Channel Flag"` | ORGANIZATIONSUMMARY.TYPE | Digital 1, Physical 2 | NUMBER |
| `"Email Capture Flag"` | CUSTOMERSUMMARY.EMAIL | 'Unknown' → N, else Y | VARCHAR |
| `IsJcrew`, `IsFactory` (JCFA) | Loyalty enrollment brand | 1/0 | NUMBER |
| `session_flag` (JCFA) | GA4 session | Session found → 1 | NUMBER |

---

#### Transformations

1. **Promo allocation** (`int_transaction_lines__allocated_to_promos`) — `measure / COUNT(messageid) OVER (PARTITION BY sourcetransactionitemnumber, transactionid)` when a promo message exists.
2. **Marketing channel** — `classify_marketing_channel()` macro, shared with `dim_ga_channel`, then lookup of `ID`.
3. **Loyalty tier codes** — tier names from `fact_transaction_loyalty_tier` mapped to codes (JCFA 6–9, MW 1–5) before hashing.
4. **Status type (JCFA)** — `jc_status` / `fa_status` = `C_STATUSTYPEBRAND` split by `OS.LEVEL1CODE`.
5. **GA4 session (JCFA)** — first session per `transaction_id` (`ROW_NUMBER` with non-deterministic order).

---

#### Data Quality Checks

**Reconciliation:** `SUM("Sale Revenue")` per transaction = CDP `SUM(SALEREVENUE)` (validates allocation and fan-out).
**Referential Integrity:** All FK/hash columns resolve to their dimensions; monitor `"Channel Key" = 0`.
**Completeness:** `"Master Customer Key"` not null; `"Transaction ID"` not null in Part 1.
**Uniqueness:** `transaction_line_key` = `generate_surrogate_key(["Transaction ID", "Product ID", "Promo Code", "Master Customer Key"])` unique. This grain is guaranteed once category fan-out is removed (D14).

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='"Transaction ID"',
        alias='Adhoc_Transaction',        -- 'Adhoc_Transaction_MW' for MW
        cluster_by=['"Transaction Date"'],
        tags=['fact', 'transaction', 'jc']
    )
}}
```

Target configuration after the parallel run; phase 1 uses `materialized='table'` (see consideration 8).

---

## Model Dependencies

```
staging + intermediate models (above)
dim_master_customer_key, dim_promo, dim_ga_channel
fact_transaction_loyalty_tier__{jc,mw}
    ↓
fact_transaction__jc, fact_transaction__mw
```

Run order: `dim_master_customer_key`, `dim_promo`, `dim_ga_channel`, `fact_customer_weekly_loyalty_tier` → `fact_transaction_loyalty_tier` → `fact_transaction`.

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `fact_transaction__mw` (table) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `fact_transaction__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `fact_transaction` — public **view**: `UNION ALL` of both brand tables, with `brand_source` and `_dbt_loaded_at` | `PROD_DATASTORE.MARKETING` |

Each brand refreshes on its own schedule, and the view reflects it immediately. The legacy compatibility view maps to the brand table.

---

## Special Considerations

### 1. Promo Allocation Formulas — Decision D31 (Δ)
In both procedures, when a promo message exists, five measures divide the wrong column (copy-paste error). DBT divides each measure by its own column:

| Output | Legacy (wrong) | DBT |
|---|---|---|
| `"Other Revenue"` | QUANTITY ÷ n | OTHERREVENUE ÷ n |
| `"Discount"` | COSTBASIS ÷ n | DISCOUNT ÷ n |
| `"Loyalty Points Redeemed"` | SHIPPINGCOST ÷ n | C_LOYALTYPOINTSREDEEMED ÷ n |
| `"Loyalty Points Earned"` | SHIPPINGCOST ÷ n | C_LOYALTYPOINTSEARNED ÷ n |
| `"Shipping Revenue"` | OTHERCOST ÷ n | SHIPPINGREVENUE ÷ n |

`n` = `COUNT(messageid) OVER (PARTITION BY sourcetransactionitemnumber, transactionid)`. Lines without a promo already used the right column, so only promo lines change. Reconciliation test: `SUM(measure)` per transaction = CDP line total.

### 2. Row Fan-out — Decisions D14 / D32
- **Category fan-out (Δ):** Removed. Products join through `int_product_categories__ranked_primary` (one category per product).
- **`"Promo …"` measures:** Kept as **semi-additive**. Each promo row carries the full line value, so it can be read per promo but must not be summed across `"Promo Id"`. Column descriptions in `schema.yml` and the BI semantic layer state this. The allocated measures (`"Sale Revenue"` etc.) are fully additive.

### 3. MW Channel Date Cutover — Decision D33 (Δ MW)
`classify_marketing_channel(date_id)` receives the transaction date key (`dim_marketing_date."Id"`) in both brands. In MW, the legacy code compared the **transaction ID** (`TS.ID`) to `'20230528'`.

### 4. Dimensions for Every Key
- `"Hash Key - Status Type"` (JCFA) and `"HASHKEY_StatusType MW"` → [dim_transaction_status_type_brand](dim_transaction_status_type_brand.md) (D20)
- MW `"Product ID"` → `dim_marketing_product` MW branch (D13)
- GA4 `"geo id"` / `"channel id"` / `"device id"` → [dim_ga4_geography](dim_ga4_geography.md), [dim_ga4_channel](dim_ga4_channel.md), [dim_ga4_device](dim_ga4_device.md). The geo key uses the new separator-safe hash (D42), so `fact_transaction__jc` is rebuilt in the same release.

### 5. Brand Alignment — Decision D34 (Δ)

| Item | Legacy JCFA | Legacy MW | DBT (both) |
|---|---|---|---|
| Promo / fact window | FY ≥ 2024 | promos FY ≥ 2023, fact FY ≥ 2024 | FY ≥ var `marketing_fact_start_fiscal_year` (2024) |
| Exclude today's partial day | Yes | No | Yes |
| Part 1 + Part 2 | `UNION` | `UNION ALL` | `UNION ALL` (parts are disjoint) |
| Customer-only `"Promo Id"` / `"Channel Key"` | NULL / NULL | 0 / 0 | 0 / 0 (D16) |
| Transactions with promo but no promo dim match | NULL `"Promo Id"` | NULL | 0 (D16) |
| Customer attributes join | Inner | Left | Left |

### 6. Hardcoded Values — Decision D04
Campaign lists and welcome emails → seeds. `2024-01-01` payment start, `20240202` sign-up cutoff, FY2024 start and `20230528` channel cutover → vars.

### 7. GA4 Session Match — Decision D35
`int_ga4_sessions__joined_to_transactions` keeps one session per transaction with `ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY session_date, session_key)`, which is deterministic. The legacy order was by `transaction_id` only.

### 8. Materialization
Phase 1 is a `table`, matching the legacy full rebuild, for the parallel run (D01). After reconciliation, switch to incremental (`delete+insert` on `"Transaction Date"` with a var-driven look-back). Customer-only rows move to `fact_customer_no_transaction__{jc,mw}`, which is rebuilt every run, and a view unions them back under the legacy alias.

---

## Future Enhancements
1. **Unified fact:** One `fact_transaction` with a `brand_source` column and conformed column set.
2. **Incremental loading** by transaction date with late-arriving look-back.
3. **Separate promo bridge:** `bridge_transaction_line_promo` instead of splitting measures in the fact.
4. **GA4 session key:** Carry `session_key` from the GA4 match so transactions can be joined to `fact_ga4_session_item`.
