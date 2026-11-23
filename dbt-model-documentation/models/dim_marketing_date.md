# Date Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_marketing_date` model in DBT, replacing `EDW_MARKETING_PRD.XFRM.USP_POPULATE_DATE` which truncates and reloads `RPT.DATE`. The dimension provides the fiscal / calendar date attributes used by all marketing reporting, including the **Completed Week Flag** that the loyalty tier models rely on.

### Granularity

1 row per calendar date (`"Id"`, YYYYMMDD) for the full `"Dim Date"` range through the end of next fiscal year (D02; legacy: FY−2 through yesterday).

### Purpose

- **Fiscal Calendar:** Fiscal year / quarter / month / week attributes for reporting
- **Year-over-Year:** Shifted and unshifted last-year date keys
- **Completed Week Flag:** Identifies dates that belong to a fully completed fiscal week
- **Week Sequencing:** Continuous fiscal week sequence number for period-over-period logic

---

## Model Architecture

```
Staging Layer
dim_date_expanded        (EDW_MARKETING_PRD.ANALYTICS."Dim Date")
dim_date_expanded                  (EDWPRD.RPT."Date Exp")
    ↓
dim_marketing_date  (alias: RPT.DATE)
```

---

## Dimension Model

### dim_marketing_date.sql

#### Purpose
Single source of truth for fiscal calendar attributes in the marketing mart. Consumed by `fact_transaction_loyalty_tier` (via `"Completed Week Flag"`) and by BI.

#### Granularity
- **One row per date**
- Primary Key: `"Id"` (NUMBER, YYYYMMDD)

#### Source Tables & Join Logic

```sql
FROM {{ ref('dim_date_expanded') }} AS t
LEFT JOIN completed_dates AS c            -- derived from "Dim Date" (D02)
    ON t.id = c.id
LEFT JOIN {{ ref('dim_date_expanded') }} AS dx
    ON dx."Date Key" = t.id
WHERE t."Date" <= {{ fiscal_year_end_date(years_ahead=1) }}     -- D02: full calendar
```

`completed_dates` = all dates up to the most recent fiscal week-end date before today (`"Fiscal Day Of Week" = 7`), from `"Dim Date"` itself (D02).

#### Fields Included

**Keys & Identifiers:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Id"` | Dim Date.ID | Passthrough | NUMBER (PK) | Date key, YYYYMMDD |
| `"Date"` | Dim Date."Date" | Passthrough | DATE | Calendar date |

**Fiscal Attributes:** Passthrough from `"Dim Date"`: `"Fiscal Year Name"`, `"Fiscal Year"`, `"Fiscal Quarter Name"`, `"Fiscal Quarter"`, `"Fiscal Month"`, `"Fiscal Week Name"`, `"Fiscal Week"`, `"Fiscal Day Of Month"`, `"Fiscal Year Month"`, `"Fiscal Day Of Week"`, `"Fiscal Day Of Quarter"`, `"Fiscal Day Of Year"`.

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Fiscal Month Name"` | Dim Date / Date Exp | `COALESCE("Fiscal Month Name", "Month")` | VARCHAR | Fills gaps from `Date Exp` |
| `"Fiscal Week Sequence Number"` | Derived | `DENSE_RANK() OVER (ORDER BY "Fiscal Year", "Fiscal Week")` | NUMBER | Continuous week counter |

**Calendar Attributes:** Passthrough: `"Calendar Year"`, `"Calendar Month"`, `"Calendar Month Name"`, `"Calendar Quarter"`, `"Calendar Week"`, `"Calendar Week Name"`.

**Last Year Attributes:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Last Year Id"` | Dim Date / Date Exp | `COALESCE("Last Year Id", "LY Shift Date Key")` | NUMBER | Shifted (same fiscal day) LY key |
| `"Last Year Date"` | Dim Date / Date Exp | `COALESCE("Last Year Date", TO_DATE(TO_CHAR("LY Shift Date Key"),'YYYYMMDD'))` | DATE | Shifted LY date |
| `"Last Year Unshifted Id"` | Dim Date / Date Exp | `COALESCE("Last Year Unshifted Id", "LY Date Key")` | NUMBER | Same calendar date LY |

**Flags & Audit:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Completed Week Flag"` | Derived | `CASE WHEN c.id IS NULL THEN 0 ELSE 1 END` | NUMBER(0/1) | 1 when date falls in a completed fiscal week |
| `"Is Future Date"` | Derived | `"Date" > CURRENT_DATE - 1` (new, D02) | BOOLEAN | Lets BI hide dates after yesterday |
| `"Last Modified Date"` | Generated | `CURRENT_TIMESTAMP` | TIMESTAMP | Load timestamp |

---

#### Transformations

1. **Rolling window macros (D02)** — `fiscal_year_start_id(years_back)`, `last_completed_week_end_id()` and `fiscal_year_end_date(years_ahead)` read `dim_marketing_date`. Facts use them; `dim_marketing_date` itself is no longer trimmed.
2. **Completed week detection** — dates ≤ latest `"Fiscal Day Of Week" = 7` date before today.
3. **LY fallbacks** — `COALESCE` with `"Date Exp"`.

---

#### Data Quality Checks

**Uniqueness:** `"Id"` unique and not null.
**Completeness:** No date gaps between min and max `"Date"` (`dbt_utils.sequential_values` or a date-spine test).
**Business Logic:** `"Completed Week Flag" = 0` only for dates in the current, incomplete fiscal week; `"Fiscal Day Of Week"` between 1 and 7.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='DATE',
        unique_key='"Id"',
        tags=['dimension', 'date', 'shared']
    )
}}
```

---

## Model Dependencies

```
dim_date_expanded
dim_date_expanded
    ↓
dim_marketing_date
    ↓
all facts (D02: single calendar)
```

---

## Refresh Pipeline (D48)

Built by the **Shared Daily** job only (`PROD_DATASTORE.MARKETING`, table). Brand and GA4 pipelines read it without rebuilding it (D48).

---

## Special Considerations

### 1. Single Calendar for All Models — Decision D02
**Current Approach:** Attributes from `ANALYTICS."Dim Date"`, completed-week logic from `CDP_JC.PUBLIC.TIMESUMMARY`, fallbacks from `EDWPRD.RPT."Date Exp"`. Other procedures join to three different TIMESUMMARY copies.

**Decision:** `dim_marketing_date` is the only calendar in the DBT project. Every fact joins to it instead of a TIMESUMMARY copy. Completed-week logic is computed from `"Dim Date"` itself (`"Fiscal Day Of Week" = 7`). Test **V1** checks that the TIMESUMMARY copies agree with `"Dim Date"` before the switch.

### 2. Full Calendar — Decision D02
**Decision:** Remove the FY−2 / yesterday filter. `dim_marketing_date` covers the full `"Dim Date"` range through the end of next fiscal year, so year-end tiers, coupon expiration dates and LY lookups always resolve. Rolling windows move into the facts via `fiscal_year_start_id(years_back)`.
**Impact:** `RPT.DATE` gains rows (Schema). Add `"Is Future Date"` (`"Date" > CURRENT_DATE - 1`) so BI can keep today's default filter.

### 3. Completed Week Flag
`"Completed Week Flag"` = 1 when `"Date"` ≤ the latest fiscal week-end before today (and 0 for future dates). The meaning is unchanged.

---

## Future Enhancements
1. **Retire TIMESUMMARY copies** from staging once V1 has passed for a full fiscal year.
