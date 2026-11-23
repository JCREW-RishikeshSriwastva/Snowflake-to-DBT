# Loyalty Coupon Usage Fact - DBT Model Design

## Overview

This document outlines the approach to building the `fact_coupon_usage` models in DBT, replacing:

| Procedure | Program | Target |
|---|---|---|
| `USP_POPULATE_PASSPORT_COUPON_STATS_AND_USAGE` | J.Crew Passport (JCFA) | `RPT."PASSPORT COUPON STATS AND USAGE"` |
| `USP_POPULATE_MADEWELL_COUPON_STATS_AND_USAGE` | Madewell Insider (MW) | `RPT."MADEWELL COUPON STATS AND USAGE"` |

The fact tracks loyalty reward coupons from issue to redemption, linking used coupons to the demand transactions they were applied to, so marketing can measure coupon redemption rates, days-to-use and attributed demand revenue.

### Granularity

1 row per coupon code × redeeming transaction (coupons with no transaction appear once with NULL measures).

### Purpose

- **Coupon Lifecycle:** Issue, expiration, used dates; status; days to usage
- **Redemption Attribution:** Demand revenue / units / cost / reward amount of the transaction using the coupon
- **Segmentation:** Loyalty tier at issue, redemption brand, channel, customer status type, employee flag
- **JCCC (Passport only):** Card tender and cardholder flags

---

## Model Architecture

```
Sources / Staging
stg_cdp__{jc,mw}_loyalty_coupons            (LOYALTY.*_PRD.PRD_*_COUPONS)
stg_cdp__{jc,mw}_loyalty_events             (LOYALTY.*_PRD.PRD_*_EVENTS)
stg_cdp__jc_loyalty_trans_rewards     (LOYALTY.JC_PRD.T_LOY_TRANS_REWARDS — pre-Aug-2023 history, both brands)
stg_jccc__identities            (Passport only)
int_transactions_{jc,mw}__enriched, customersummary, organizationsummary, customer, mastercustomer
dim_marketing_date (D02)
fact_customer_weekly_loyalty_tier__{jc,mw}   (replaces rpt.customer[_jc]_snapshot_tier - D30)
dim_organization                          (replaces RPT."ORGANIZATION SUMMARY" - D11)
    ↓
Intermediate
int_loyalty_reward_events_{jc,mw}__split_to_codes   (split reward / offer codes per order)
int_demand_transactions_{jc,mw}__aggregated_to_orders    (DMD_TRANS)
int_jccc_identities__mapped_to_customers            (Passport only)
    ↓
fact_coupon_usage__jc  (alias: RPT."PASSPORT COUPON STATS AND USAGE")
fact_coupon_usage__mw    (alias: RPT."MADEWELL COUPON STATS AND USAGE")
```

---

## Fact Model

### fact_coupon_usage__jc.sql / fact_coupon_usage__mw.sql

#### Purpose
Coupon redemption and attributed demand reporting.

#### Granularity
Union of three populations:
1. **Used after Nov-2023 (new platform):** reward events (`type = 'purchase'`, reward codes and offer codes split with `SPLIT_TO_TABLE`) → coupon → demand transaction (`ORDER_ID = TRANSACTIONID`).
2. **Used before Nov-2023 (legacy):** coupons matched to `T_LOY_TRANS_REWARDS` (`ORDERDATE <= '20230803'`) on `LOWER(code) = LOWER(rewards)`.
3. **Coupons without a matched transaction.**

Proposed key: `generate_surrogate_key(['"Code"', '"Transaction ID"'])` — unique test in DBT.

#### Source Tables & Join Logic

```sql
-- Population 1 (Passport shown; MW equivalent)
FROM int_loyalty_reward_events_jc__split_to_codes R
LEFT JOIN stg_cdp__jc_loyalty_coupons C
       ON C.loyalty_customer_id = R.loyalty_customer_id
      AND C.external_customer_id = R.external_customer_id
      AND C.code = R.reward_code
LEFT JOIN int_jccc_identities__mapped_to_customers CU ON CU.external_customer_id = C.external_customer_id
LEFT JOIN int_demand_transactions_jc__aggregated_to_orders TS ON R.order_id = TS.transactionid
LEFT JOIN {{ ref('dim_marketing_date') }} rd ON rd."Date" = DATE(C.redeemed_at)        -- issue date (D02)
LEFT JOIN customer_weekly_tier CSU ON C.external_customer_id = CSU.external_customer_id
                                  AND CSU.fiscalyear = rd.fiscalyear AND CSU.fiscalweek = rd.fiscalweek
LEFT JOIN {{ ref('dim_marketing_date') }} ed / ud ON expires_at / used_at
GROUP BY ALL
```

`int_demand_transactions__aggregated_to_orders` = transaction lines with `SUBTYPE IN ('Shipped','Demand')` (JCFA FY ≥ 2022; MW date key ≥ 20210904), summed per transaction with organization, channel, employee flag and status type.

#### Fields Included

**Keys & Dates:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"MCID"` (Passport) | JCCC identity map | mastercustomerid of cardholder mapping | VARCHAR | Master customer |
| `"Code"` | COUPONS.CODE | `COALESCE(C.CODE, R.ORDER_ID)` in population 1 | VARCHAR | Coupon code |
| `"Loyalty Coupon Id"` | COUPONS.LOYALTY_COUPON_ID | Passthrough (Passport alias misspelt `"Loyalty Coupan Id"` internally) | NUMBER | Coupon ID |
| `"Issue Date Id"` | COUPONS.REDEEMED_AT | Date key of points-to-coupon redemption | NUMBER | Issue date |
| `"Expiration Date Id"` | COUPONS.EXPIRES_AT | Date key | NUMBER | Expiry |
| `"Used Date Id"` | COUPONS.USED_AT | Date key | NUMBER | Usage date |
| `"Transaction Date Id"` | Transaction / event date | Date key | NUMBER | Purchase date |
| `"Transactions"` | TRANSACTIONID / ORDER_ID | Passthrough (selected as "Transaction ID") | VARCHAR | Transaction |
| `"Organization Id"` / `"Organization ID"` | dim_organization."Id" | Left join on transaction organizationid (D11) | VARCHAR | Store |

**Attributes:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"Brand"` / `"Brand Sort"` | Constant | `'JCFA'` or `'Madewell'` / 3 | VARCHAR / NUMBER |
| `"Redemption Brand"` | ORGANIZATIONSUMMARY.C_BRAND | Passthrough | VARCHAR |
| `"Loyalty Tier"` | Weekly tier at issue week; Passport falls back to `TIER_AT_EVENT`, legacy `R.TIER`, transaction tier, sign-up date | `COALESCE(…, 'Non-Loyalty')` | VARCHAR |
| `"Reward Name"` | COUPONS.POS_CODE / event POS code | Passport: code prefix `6858%` → fa-rtl-acquisition, `6848%` → 20-FP-FACTORY | VARCHAR |
| `"Status"` | COUPONS.STATUS | Passthrough | VARCHAR |
| `"Days to Usage"` | REDEEMED_AT, USED_AT | `DATEDIFF(day, …)` | NUMBER |
| `"Distribution Channel"` | ORGANIZATIONSUMMARY.TYPE | Digital → Direct, Physical → Retail | VARCHAR |
| `"Status Type"` | C_STATUSTYPE (MW) / C_STATUSTYPEBRAND (JCFA) | New 1, Continuing 2, Reactivated 3 | NUMBER |
| `"Employee Flag"` | C_EMPLOYEEFLAG, C_EMPLOYEEENDDATE | Employee on transaction date → 1; default 0 (D08) | NUMBER |
| `"JCCC Tender"` (Passport) | C_PLCCFLAG, C_COBRANDFLAG | `is_plcc_tender OR is_cobrand_tender` → Yes (D07) | VARCHAR |
| `"JCCC Cardholder"` (Passport) | CUSTOMERSUMMARY flags via identity map | Either flag 'Y' → Yes | VARCHAR |
| `"JCCC Customers / Cardholders filter"` (Passport) | Derived | Tender = Yes and Cardholder = Yes | VARCHAR |

**Measures (only when a reward code matched):** `"DMD Revenue"` (SUM SALEREVENUE), `"DMD Units"` (SUM QUANTITY), `"DMD Cost Basis"` (SUM COSTBASIS), `"Rewards Amount"` (MAX C_REWARDSREDEEMED per transaction, then SUM).

---

#### Data Quality Checks

**Uniqueness:** (`"Code"`, `"Transactions"`) unique (`"Transactions"` NULL for coupons without a transaction).
**Completeness:** Every coupon in `PRD_*_COUPONS` appears at least once.
**Reconciliation:** `"DMD Revenue"` ≤ transaction revenue for the order.
**Accepted Values:** `"Loyalty Tier"` per program; `"Status Type"` in (1,2,3) or NULL.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='PASSPORT COUPON STATS AND USAGE',   -- 'MADEWELL COUPON STATS AND USAGE'
        tags=['fact', 'loyalty', 'coupon', 'jc']
    )
}}
```

---

## Model Dependencies

```
stg_cdp__{jc,mw}_loyalty_coupons / __events, stg_cdp__jc_loyalty_trans_rewards, stg_jccc__identities
int_transactions_{jc,mw}__enriched, int_customers_{jc,mw}__enriched, stg_cdp__{jc,mw}_organization, dim_marketing_date
fact_customer_weekly_loyalty_tier__{jc,mw}   (D30)
dim_organization                            (D11)
    ↓
int_loyalty_reward_events__split_to_codes, int_demand_transactions__aggregated_to_orders, int_jccc_identities__mapped_to_customers
    ↓
fact_coupon_usage__jc, fact_coupon_usage__mw
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `fact_coupon_usage__mw` (table) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `fact_coupon_usage__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `fact_coupon_usage` — public **view**: `UNION ALL` of both brand tables, with `brand_source` and `_dbt_loaded_at` | `PROD_DATASTORE.MARKETING` |

Each brand refreshes on its own schedule, and the view reflects it immediately. The legacy compatibility view maps to the brand table.

---

## Special Considerations

### 1. Upstream Tables — Decisions D30 / D11
- `rpt.customer_snapshot_tier` / `rpt.customer_jc_snapshot_tier` → `ref('fact_customer_weekly_loyalty_tier__{mw,jc}')`. The columns used (`date`, `fiscalyear`, `fiscalweek`, `loyalty_id`, `loyalty_tier`) all exist there. Test **V7** compares the legacy tables during the parallel run.
- `RPT."ORGANIZATION SUMMARY"` → `ref('dim_organization')`, **left** joined on `"Id" = ts.organizationid`. `"Organization Id"` outputs the store `"Id"`, the same value space as `fact_transaction."Organization ID"`. Test **V6** checks coverage.

### 2. Employee Flag — Decision D08 (Δ)
`"Employee Flag"` = 1 when the customer was an employee **on the transaction date**:
```sql
c_employeeflag = 'Y'
AND DATE(c_employeestartdate) <= DATE(transactiondate)
AND (c_employeeenddate IS NULL OR DATE(c_employeeenddate) >= DATE(transactiondate))
```
This is the same rule as `fact_transaction."Employee Status at Transaction"`. Rows without a transaction get 0. The legacy rule (`end date IS NOT NULL`) flagged *former* employees.

### 3. JCCC Flags — Decision D07
`"JCCC Tender"` = `is_plcc_tender OR is_cobrand_tender` from staging. These accept both `'Y'` and the numeric codes, so this fact and `dim_transaction_jccc` always agree.

### 4. MW Specifics — Decisions D36 / D37 (Δ MW)
- MW legacy rewards filter `T_LOY_TRANS_REWARDS.BRAND = 'MW'`, the mirror of Passport's `BRAND <> 'MW'`.
- MW `DMD_TRANS` uses **left** joins to customer and organization, as Passport does. Transactions are no longer dropped when the customer or store row is missing.
- `SUBSTR(c_loyaltyflag, 5)` as the external customer ID is kept (MW loyalty flag format).
- MW "no transaction" rows keep `"Transaction Date Id"` = used date for legacy (≤ var `legacy_loyalty_reward_cutoff`) coupons.

### 5. Anti-joins — Decision D38
`CODE NOT IN (SELECT …)` becomes `NOT EXISTS`. The result is the same; NULL-safe and faster.

### 6. Event Code Pairing — Decision D39
Index pairing is kept. A singular test (warn) flags purchase events where the `OFFERS_REDEEMED` and `OFFER_POS_CODE` lists have different element counts.

### 7. Calendar — Decision D02
Issue / expiration / used / transaction date IDs come from `dim_marketing_date`, which now covers future dates, so expiration dates always resolve.

---

## Future Enhancements
1. **Separate coupon dimension:** `dim_loyalty_coupon` (one row per coupon) + `fact_coupon_redemption` (one row per coupon × transaction).
2. **Retire legacy branch** once pre-Aug-2023 history is frozen as a static table.
3. **Unified program model** with a `program` column.
