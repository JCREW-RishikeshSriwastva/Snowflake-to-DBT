# Transaction Loyalty Tier - DBT Model Design

## Overview

This document outlines the approach to building the `fact_transaction_loyalty_tier` models in DBT, replacing:

| Procedure | Program | Target |
|---|---|---|
| `USP_POPULATE_PASSPORT_LOYALTY_TIER` | J.Crew Passport (JCFA, `CDP_JC`) | `RPT."PASSPORT LOYALTY TIER"` |
| `USP_POPULATE_MADEWELL_LOYALTY_TIER` | Madewell Insider (MW, `CDP`) | `RPT."MADEWELL LOYALTY TIER"` |

For every customer transaction, the model looks up the customer's loyalty tier as of the transaction week, the month end, quarter end, year end, same week last year, and the prior week. It feeds the `"Hash Key - Loyalty Tier"` on `fact_transaction` and the `dim_loyalty_tier_snapshot` dimension.

### Granularity

1 row per `"MasterCustomer ID"` + `"Date Key"` + `"MasterCustomer Transaction Sequence"` (distinct transactions; not line level).

### Purpose

- **Tier at Time of Purchase:** Weekly tier for the transaction week
- **Period-end Tiers:** Month / quarter / year tier for period reporting
- **YoY Comparison:** Tier at the same point last year
- **Current Week Handling:** Uses last week's tier for transactions in the incomplete current week

---

## Model Architecture

```
fact_customer_weekly_loyalty_tier__{jc,mw}    (weekly tier)
int_transactions_{jc,mw}__enriched
dim_marketing_date ("Completed Week Flag", "Fiscal Week Sequence Number", period end dates - D02/D28)
    ↓
int_loyalty_tiers_{jc,mw}__filtered_to_period_end   (BY_MONTH / BY_QUARTER / BY_YEAR / BY_YEAR_LY)
    ↓
fact_transaction_loyalty_tier__{jc,mw}  (alias: RPT."PASSPORT LOYALTY TIER" / RPT."MADEWELL LOYALTY TIER")
```

---

## Fact Model

### fact_transaction_loyalty_tier__jc.sql / __mw.sql

#### Purpose
Attach point-in-time loyalty tiers to each customer transaction.

#### Granularity
- One row per master customer transaction
- Proposed Primary Key: `generate_surrogate_key(['"MasterCustomer ID"','"Date Key"','"MasterCustomer Transaction Sequence"'])`

#### Source Tables & Join Logic

```sql
-- Part 1: completed weeks (StartDate = first day of FY-2 .. EndDate = last completed week end)
FROM transactions ts                                    -- DISTINCT mastercustomerid, transactiontimestampfk,
                                                        -- mastercustomertransactionsequence; mastercustomerid <> '-1'
JOIN {{ ref('dim_marketing_date') }} t   ON ts.transactiontimestampfk = t."Id"
LEFT JOIN weekly_tier csu     ON same master, t.fiscalyear, t.fiscalweek
LEFT JOIN weekly_tier lw_tier ON same master, week_seq = t."Fiscal Week Sequence Number" - 1   -- D28
LEFT JOIN by_month   csu_m    ON same master, fiscalyear, fiscalmonth
LEFT JOIN by_quarter csu_q    ON same master, fiscalyear, fiscalquarter
LEFT JOIN by_year    csu_y    ON same master, fiscalyear
LEFT JOIN by_year_ly csu_ly   ON same master, fiscalyear

UNION

-- Part 2: current incomplete week — all tiers = previous week's tier
FROM transactions ts
JOIN {{ ref('dim_marketing_date') }} t ON ts.transactiontimestampfk = t."Id"
JOIN {{ ref('dim_marketing_date') }} dt ON ts.transactiontimestampfk = dt."Id" AND dt."Completed Week Flag" = 0
LEFT JOIN weekly_tier csu   ON same master, week_seq = t."Fiscal Week Sequence Number" - 1     -- D28
LEFT JOIN by_year_ly csu_ly ON same master, fiscalyear
```

Period-end tier sets (`int_loyalty_tiers__filtered_to_period_end`) = rows of the weekly tier model whose `date` is the last week-end date of the fiscal month / quarter / year, bounded by the last completed week (D28). The legacy extra read of year-end snapshots from the loyalty source (`tier_2024_fy`) is removed.

All calendar joins use `dim_marketing_date` (D02).

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"MasterCustomer ID"` | TRANSACTIONSUMMARY.MASTERCUSTOMERID | Passthrough | VARCHAR | Master customer |
| `"Date Key"` | dim_marketing_date."Id" | via `transactiontimestampfk` | NUMBER(38,0) | Transaction date key |
| `"MasterCustomer Transaction Sequence"` | TRANSACTIONSUMMARY.MASTERCUSTOMERTRANSACTIONSEQUENCE | Passthrough | NUMBER(38,0) | Customer's transaction sequence |
| `"Loyalty Tier"` | weekly tier | `COALESCE(loyalty_tier,'Non-Loyalty')` | VARCHAR | Tier in transaction week |
| `"Loyalty Flag"` | Derived | Tier <> Non-Loyalty → Loyalty | VARCHAR | Loyalty member flag |
| `"Loyalty Tier Month"` | by_month | COALESCE → Non-Loyalty | VARCHAR | Tier at fiscal month end |
| `"Loyalty Tier Quarter"` | by_quarter | COALESCE → Non-Loyalty | VARCHAR | Tier at fiscal quarter end |
| `"Loyalty Tier Year"` | by_year | COALESCE → Non-Loyalty | VARCHAR | Tier at fiscal year end |
| `"Loyalty Tier Year LY"` | by_year_ly | COALESCE → Non-Loyalty | VARCHAR | Tier at same week last year |
| `"LW Loyalty Tier"` | weekly tier (week − 1) | COALESCE → Non-Loyalty | VARCHAR | Prior week tier |
| `"Last Modified Date"` | Generated | `CURRENT_TIMESTAMP` | TIMESTAMP_NTZ | Audit |

---

#### Transformations

1. **Window parameters** (procedure variables → DBT macros/vars):
   - `StartDate` = first date ID of FY−2; `EndDate` = last completed fiscal week end ID
   - `CompletedYear`, `LastCompletedWeek`, `LastCompletedWeekDateId`
2. **Current-week substitution** — Part 2 assigns last week's tier to every period column.

---

#### Data Quality Checks

**Uniqueness:** (`"MasterCustomer ID"`, `"Date Key"`, `"MasterCustomer Transaction Sequence"`) unique. Part 1 (completed weeks) and Part 2 (current week) cover disjoint dates, and the weekly tier model is unique (D27), so the parts combine with `UNION ALL`.
**Completeness:** No NULL tier columns (all coalesced).
**Referential Integrity:** `"Date Key"` exists in `dim_marketing_date`.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='PASSPORT LOYALTY TIER',   -- 'MADEWELL LOYALTY TIER' for __mw
        tags=['fact', 'loyalty', 'jc']
    )
}}
```

The procedure builds into `TEMP` then drops/renames; DBT `table` materialization already swaps atomically.

---

## Model Dependencies

```
fact_customer_weekly_loyalty_tier__{jc,mw}
dim_marketing_date
int_transactions_{jc,mw}__enriched
    ↓
fact_transaction_loyalty_tier__{jc,mw}
    ↓
dim_loyalty_tier_snapshot, fact_transaction__{jc,mw}
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `fact_transaction_loyalty_tier__mw` (table) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `fact_transaction_loyalty_tier__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `fact_transaction_loyalty_tier` — public **view**: `UNION ALL` of both brand tables, with `brand_source` and `_dbt_loaded_at` | `PROD_DATASTORE.MARKETING` |

Each brand refreshes on its own schedule, and the view reflects it immediately. The legacy compatibility view maps to the brand table.

---

## Special Considerations

### 1. Hardcoded Fiscal Years and Dates — Decision D28 (Δ after FY2026)
The legacy hardcodes are replaced with values derived from `dim_marketing_date`:

| Legacy | DBT rule |
|---|---|
| `LastCompletedWeek`, `LastCompletedWeekDateId` filtered `FISCALYEAR = 2026` | Week / date ID of `last_completed_week_end_id()` (any year) |
| `SNAPSHOT_DATE_YEAR`: `fiscalyear IN (2023, 2026)` | For each fiscal year in the window: its final week-end date; current year: last completed week end |
| `tier_2024_fy` reading `'2026-01-31'`, `'2025-01-26'` from the loyalty source | Not needed once the weekly history (D27) contains every year-end week; `by_year` then reads the weekly tier model only. **Cut-over step:** backfill any fiscal-year-end week missing from the cloned `rpt.prd_*_customers_snapshot` from the loyalty source (one-off `dbt run-operation backfill_loyalty_year_end`). These are the weeks the legacy code read by hardcoded date. |
| `SNAPSHOT_DATE_YEAR_LY`: `CompletedYear − 1`, week ≤ `LastCompletedWeek` | Same rule, derived dynamically |

**Rule:** Year tier = tier at the fiscal year's final week end (current year: last completed week). Month and quarter tiers use the same rule per period. LY tier = tier at the same fiscal week last year.

### 2. Previous Week Across Year Boundary — Decision D28 (Δ)
"LW" joins on `"Fiscal Week Sequence Number" − 1` from `dim_marketing_date` instead of `fiscalweek − 1` in the same year, so week 1 now gets the previous year's last week instead of Non-Loyalty.

### 3. Single Calendar — Decision D02
All TIMESUMMARY joins (MW, JC and ANALYTICS copies) are replaced by `dim_marketing_date`.

### 4. Shared Logic
JC and MW use one model pattern (macro `transaction_loyalty_tier(program)`), parameterized by program: source schema and `seed_loyalty_tier` sort scheme.

---

## Future Enhancements
1. **Incremental by week:** Only recompute the latest weeks.
2. **Customer-period grain:** A customer × fiscal period tier table would serve both this model and customer reporting without per-transaction duplication.
