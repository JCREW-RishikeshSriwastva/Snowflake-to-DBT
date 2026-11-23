# Loyalty Tier Snapshot Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_loyalty_tier_snapshot` model in DBT, replacing `USP_POPULATE_CUSTOMER_SNAPSHOT_LOYALTY_TIER_ADHOC` which rebuilds `RPT."Customer - Snapshot_Loyalty_Tier"`. It is a junk dimension of the distinct tier combinations (week / month / quarter / year / LY / last week) produced by the transaction loyalty tier models, encoded as numeric tier codes.

### Granularity

1 row per distinct combination of numeric tier codes across both programs.

### Purpose

- **Tier Filters:** Lets BI filter transactions by tier at week, month, quarter, year, last year and last week
- **Program Separation:** Passport tiers coded 6–9, Madewell tiers coded 1–5

---

## Model Architecture

```
fact_transaction_loyalty_tier__jc  (RPT."PASSPORT LOYALTY TIER")
fact_transaction_loyalty_tier__mw  (RPT."MADEWELL LOYALTY TIER")
seed_loyalty_tier  (proposed tier → code mapping)
    ↓
dim_loyalty_tier_snapshot  (alias: RPT."Customer - Snapshot_Loyalty_Tier")
```

---

## Dimension Model

### dim_loyalty_tier_snapshot.sql

#### Granularity
- Primary Key: `"Hash Key - Loyalty Tier"` = `ABS(HASH(week|month|quarter|year|ly|lw|))` over numeric codes — identical expression to `fact_transaction."Hash Key - Loyalty Tier"`.

#### Source Tables & Join Logic

```sql
SELECT DISTINCT <coded tiers> FROM {{ ref('fact_transaction_loyalty_tier__jc') }}
UNION
SELECT DISTINCT <coded tiers> FROM {{ ref('fact_transaction_loyalty_tier__mw') }}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Hash Key - Loyalty Tier"` | Generated | `ABS(HASH(codes …))` | NUMBER (PK) | Joins to fact |
| `"Loyalty Tier Week"` | "Loyalty Tier" | JC: Green 6, Navy 7, Gold 8, else 9. MW: Insider 1, Star 2, Icon 3, Icon+ 4, else 5 | NUMBER | Week tier code |
| `"Loyalty Tier Month"` | "Loyalty Tier Month" | Same coding | NUMBER | Month-end tier code |
| `"Loyalty Tier Quarter"` | "Loyalty Tier Quarter" | Same coding | NUMBER | Quarter-end tier code |
| `"Loyalty Tier Year"` | "Loyalty Tier Year" | Same coding | NUMBER | Year-end tier code |
| `"Loyalty Tier LY Same"` | "Loyalty Tier Year LY" | Same coding | NUMBER | Same week LY tier code |
| `"LW Loyalty Sub Tier"` | "LW Loyalty Tier" | Icon+ → Icon, else same (D29) | VARCHAR | Prior week sub tier |
| `"Loyalty Tier Week Name"` … `"LW Loyalty Tier Name"` | Tier names | Passthrough (new, D29) | VARCHAR | Labels for the codes |
| `"LW Loyalty/Non-Loyalty"` | "LW Loyalty Sub Tier" | Non-Loyalty → Non-Loyalty, else Loyalty | VARCHAR | Prior week loyalty status |
| `"LW Loyalty Tier Sort"` | "LW Loyalty Tier" | JC: Green 1, Navy 2, Gold 3; MW: Insider 4, Star 5, Icon 6, Icon+ 7; Non-Loyalty 8; else 5 | NUMBER | Prior week sort |

---

#### Data Quality Checks

**Uniqueness:** `"Hash Key - Loyalty Tier"` unique. The added label columns are functionally dependent on the codes, so no new duplicates are possible.
**Referential Integrity:** All `fact_transaction."Hash Key - Loyalty Tier"` values exist.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Customer - Snapshot_Loyalty_Tier',
        unique_key='"Hash Key - Loyalty Tier"',
        tags=['dimension', 'loyalty', 'junk']
    )
}}
```

---

## Model Dependencies

```
fact_transaction_loyalty_tier__jc
fact_transaction_loyalty_tier__mw
    ↓
dim_loyalty_tier_snapshot
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_loyalty_tier_snapshot__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_loyalty_tier_snapshot__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_loyalty_tier_snapshot` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view.

---

## Special Considerations

### 1. Missing Columns in the Procedure — Decision D29
The final SELECTs reference `"LW Loyalty Sub Tier"` and `"LW Loyalty Tier"`, but neither CTE selects them, and there is a trailing comma before `FROM CTE`. The DBT model defines them explicitly from `fact_transaction_loyalty_tier`:
```sql
"LW Loyalty Tier"                                   AS lw_tier,       -- prior-week tier name
IFF("LW Loyalty Tier" = 'Icon+', 'Icon', "LW Loyalty Tier") AS "LW Loyalty Sub Tier"
```
`"LW Loyalty Tier"` is carried in the CTE so that `"LW Loyalty Tier Sort"` and the `"LW Loyalty Tier Num"` hash input can be computed. This follows the sub-tier rule used everywhere else (Icon+ → Icon).

### 2. Sort Codes — Decision D29 / D04
Existing numbering is kept because BI sorts on it. Each scheme becomes its own column in `seed_loyalty_tier`: week/month codes (Green 6 … Icon+ 4) and `"LW Loyalty Tier Sort"` (Green 1 … Icon+ 7, Non-Loyalty 8). In `"LW Loyalty Tier Sort"`, unexpected MW values get **9** instead of `ELSE 5`, which collided with Star = 5 (Δ only for unexpected values). Week/month codes are unchanged: MW 5 = Non-Loyalty there.

### 3. Label Columns
Tier name columns (`"Loyalty Tier Week Name"` etc.) are added next to the codes (Schema, additive). The code columns keep their names.

---

## Future Enhancements
1. **Seed-driven coding:** Generate the dimension as a cross join of tier codes from `seed_loyalty_tier`, independent of fact data.
2. **Labels:** Add tier name columns next to codes.
