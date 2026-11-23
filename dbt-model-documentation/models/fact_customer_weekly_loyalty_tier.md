# Customer Weekly Loyalty Tier - DBT Model Design

## Overview

This document outlines the approach to building the `fact_customer_weekly_loyalty_tier` models in DBT, replacing two parallel procedures:

| Procedure | Program | Target | Weekly loyalty history table |
|---|---|---|---|
| `USP_POPULATE_PASSPORT_CUSTOMER_TIER` (file `mastercustomer_jc_snapshot_tier.sql`) | J.Crew Passport (JCFA) | `rpt.mastercustomer_jc_snapshot_tier` | `rpt.prd_jc_customers_snapshot` |
| `USP_POPULATE_MADEWELL_CUSTOMER_TIER` (file `mastercustomer_snapshot_mw_tier.sql`) | Madewell Insider (MW) | `rpt.mastercustomer_snapshot_tier` | `rpt.prd_mw_customers_snapshot` |

The model records each master customer's loyalty tier at the end of every fiscal week. It is the basis of all "tier as of week / month / quarter / year" reporting.

### Granularity

1 row per `mastercustomerid` per fiscal year + fiscal week (target grain — see duplicate handling).

### Purpose

- **Point-in-time Tier:** Customer tier at each fiscal week end
- **Identity Resolution:** Maps loyalty IDs → CDP customer → master customer, keeping the highest tier when several loyalty accounts roll up to one master customer
- **History Capture:** Accumulates weekly loyalty-platform snapshots

---

## Model Architecture

```
Sources
loyalty.jc_prd.prd_jc_customers_snapshot  /  loyalty.mw_prd.prd_mw_customers_snapshot
dim_marketing_date (D02)
stg_cdp__{jc,mw}_customer_all, {jcrew,madewell}_cdp_master_customer
    ↓
int_loyalty_snapshots_{jc,mw}__filtered_to_week_end   (alias: rpt.prd_{jc,mw}_customers_snapshot)  [incremental, append]
    ↓
fact_customer_weekly_loyalty_tier__{jc,mw}  (alias: rpt.mastercustomer[_jc]_snapshot_tier)
```

---

## Fact Model

### int_loyalty_snapshots_jc__filtered_to_week_end.sql / __mw.sql

Appends the loyalty platform snapshot taken the day after each fiscal week end.

```sql
SELECT top_tier_name, external_customer_id,
       t."Fiscal Year" AS fiscalyear, t."Fiscal Month" AS fiscalmonth,
       t."Fiscal Week" AS fiscalweek, t."Fiscal Quarter" AS fiscalquarter,
       t."Fiscal Week Sequence Number" AS week_seq,                   -- D28
       t."Date" AS date,
       {{ loyalty_tier_sort('top_tier_name', program='jc') }} AS tier_sort
FROM {{ source('loyalty_jc', 'prd_jc_customers_snapshot') }} s
JOIN {{ ref('dim_marketing_date') }} t                                       -- D02
  ON DATE(s.snapshot_date) = t."Date" + 1
 AND t."Fiscal Day Of Week" = 7
 AND t."Fiscal Year" >= {{ var('loyalty_snapshot_start_fiscal_year') }}
WHERE s.external_customer_id IS NOT NULL
{% if is_incremental() %}
  AND t."Date" > (SELECT MAX(date) FROM {{ this }})              -- D27 idempotent
{% endif %}
```

### fact_customer_weekly_loyalty_tier__jc.sql / __mw.sql

#### Purpose
Roll weekly loyalty-account tiers up to master customer.

#### Granularity
- One row per `mastercustomerid` + `fiscalyear` + `fiscalweek`
- Proposed Primary Key: `customer_week_key` = `generate_surrogate_key(['mastercustomerid','fiscalyear','fiscalweek'])`

#### Source Tables & Join Logic

```sql
FROM {{ ref('int_loyalty_snapshots_jc__filtered_to_week_end') }} l
QUALIFY ROW_NUMBER() OVER (PARTITION BY loyalty_id, fiscalyear, fiscalweek ORDER BY tier_sort DESC) = 1
JOIN customer c         ON c.c_loyaltyid = l.loyalty_id          -- stg_cdp__jc_customer_all, c_loyaltyid NOT NULL
LEFT JOIN mastercustomer mc ON mc.customerid = c.id              -- jcrew_cdp_master_customer
WHERE mc.mastercustomerid IS NOT NULL                                                   -- D27
QUALIFY ROW_NUMBER() OVER (PARTITION BY mastercustomerid, fiscalyear, fiscalweek
                           ORDER BY tier_sort DESC, loyalty_id DESC, c.id DESC) = 1     -- D27
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `id` | CUSTOMER.ID | Passthrough | VARCHAR | CDP customer ID |
| `loyalty_id` | snapshot.EXTERNAL_CUSTOMER_ID | Passthrough | VARCHAR | Loyalty account ID |
| `loyalty_tier` | snapshot.TOP_TIER_NAME | Passthrough | VARCHAR | Green/Navy/Gold or Insider/Star/Icon/Icon+ |
| `fiscalyear`, `fiscalquarter`, `fiscalmonth`, `fiscalweek` | dim_marketing_date | Passthrough | NUMBER | Fiscal period of week end |
| `date` | dim_marketing_date."Date" | Passthrough | DATE | Fiscal week end date |
| `week_seq` | dim_marketing_date."Fiscal Week Sequence Number" | Lookup on `date` (new, D28) | NUMBER | Continuous week number for previous-week joins |
| `tier_sort` | Derived | JC: Green 1, Navy 2, Gold 3. MW: Insider 1, Star 2, Icon 3, Icon+ 4 | NUMBER | Tier rank (higher = better) |
| `mastercustomerid` | MASTERCUSTOMER.MASTERCUSTOMERID | Passthrough | VARCHAR | Master customer |

---

#### Transformations

1. **Highest tier per loyalty account per week** — `ROW_NUMBER` by `tier_sort DESC`.
2. **Highest tier per master customer per week** — `ROW_NUMBER` by `tier_sort DESC`, tie-break `loyalty_id DESC, id DESC` (D27; legacy used two `RANK`s).

---

#### Data Quality Checks

**Uniqueness:** (`mastercustomerid`, `fiscalyear`, `fiscalweek`) unique (D27).
**Completeness:** `loyalty_tier` and `mastercustomerid` not null.
**Accepted Values:** `loyalty_tier` per program.
**Freshness:** Latest `date` = last completed fiscal week end.

---

## Configuration

```sql
-- weekly history (cannot be rebuilt if the source does not retain history)
{{ config(materialized='incremental', incremental_strategy='append',
          alias='prd_jc_customers_snapshot', full_refresh=false,
          tags=['loyalty', 'jc', 'snapshot']) }}

-- master customer weekly tier
{{ config(materialized='table', alias='mastercustomer_jc_snapshot_tier',
          tags=['fact', 'loyalty', 'jc', 'weekly']) }}
```

---

## Model Dependencies

```
loyalty.{jc,mw}_prd.prd_{jc,mw}_customers_snapshot
dim_marketing_date (D02)
    ↓
int_loyalty_snapshots_{jc,mw}__filtered_to_week_end
    +  stg_cdp__{jc,mw}_customer_all, {jcrew,madewell}_cdp_master_customer
    ↓
fact_customer_weekly_loyalty_tier__{jc,mw}
    ↓
fact_transaction_loyalty_tier__{jc,mw}
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `fact_customer_weekly_loyalty_tier__mw` (table) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `fact_customer_weekly_loyalty_tier__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `fact_customer_weekly_loyalty_tier` — public **view**: `UNION ALL` of both brand tables, with `brand_source` and `_dbt_loaded_at` | `PROD_DATASTORE.MARKETING` |

Each brand refreshes on its own schedule, and the view reflects it immediately. The legacy compatibility view maps to the brand table.

---

## Special Considerations

### 1. Full Rebuild Instead of Change Detection — Decision D27
The procedure copied `customer` / `mastercustomer` into `temp.cdp[_jc]_*`, diffed them, then deleted and re-inserted the affected master customers. The output only depends on the weekly snapshot history and the current customer→master mapping, so the DBT model is a `table` rebuilt every run. The TEMP copies are retired.

### 2. Duplicate Handling — Decision D27 (Δ)
- The final tie-break uses `ROW_NUMBER() … ORDER BY tier_sort DESC, loyalty_id DESC, id DESC`, which guarantees exactly one row per master customer and week.
- Rows with NULL `mastercustomerid` (loyalty IDs with no CDP master) are excluded.

### 3. Idempotent Weekly History — Decision D27
`int_loyalty_snapshots__filtered_to_week_end` only appends weeks with `date > MAX(date)` in `{{ this }}`. Re-runs on the same day add nothing. The first run clones `rpt.prd_*_customers_snapshot` (D05).

### 4. Source History Retention — Test V5
History stays incremental, which is safe whether or not the source keeps history. If V5 shows that `loyalty.*_prd.prd_*_customers_snapshot` retains every week-end snapshot, the history model may later switch to `table`.

### 5. Coupon Tier Lookup — Decision D30
The coupon facts `ref()` this model (`loyalty_id`, `loyalty_tier`, `fiscalyear`, `fiscalweek`) instead of `rpt.customer[_jc]_snapshot_tier`. Test **V7** compares the two legacy tables in the parallel run.

---

## Future Enhancements
1. **Single cross-program model:** Union JC and MW with a `program` column.
2. **Daily tier:** Use daily snapshots if intra-week tier changes matter.
