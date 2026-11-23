# GA4 Marketing Channel Daily Fact - DBT Model Design

## Overview

This document outlines the approach to building the `fact_ga4_marketing_channel_daily` model in DBT, replacing the second statement of `USP_POPULATE_GA4`, which incrementally reloads `rpt."Fact Agg - Marketing Channel"`. The fact aggregates J.Crew GA4 session traffic and engagement by geography, channel, device and day.

### Granularity

1 row per `"geo id"` × `"channel id"` × `"device id"` × `session_date_id`.

### Purpose

- **Traffic:** Sessions, engaged sessions, distinct users
- **Engagement Funnel:** Page views, logins, welcome, PDP / search views, select / view item, cart and favorite add/remove, view cart
- **Channel Performance:** By GA4 source / medium / device / geography

---

## Model Architecture

```
Staging Layer
dim_session_jc, fact_session_jc, fact_event_jc (load window)
dim_marketing_date
    ↓
fact_ga4_marketing_channel_daily  (alias: rpt."Fact Agg - Marketing Channel")  [incremental, delete+insert by date]
```

---

## Fact Model

### fact_ga4_marketing_channel_daily.sql

#### Granularity
- Natural key: (`"geo id"`, `"channel id"`, `"device id"`, `session_date_id`)

#### Source Tables & Join Logic

```sql
WITH session_level AS (
    SELECT {{ ga4_geo_key() }} AS "geo id", {{ ga4_channel_key() }} AS "channel id",
           {{ ga4_device_key() }} AS "device id",
           ts."Id" AS session_date_id, ds.session_key,                -- D44: count from dim_session
           CASE WHEN is_engaged_session THEN 1 ELSE 0 END AS engaged_session_flag,
           fs.user_id,
           SUM(total_page_views) AS total_page_views, ...        -- per session
    FROM {{ ref('dim_session_jc') }} ds
    JOIN {{ ref('dim_marketing_date') }} ts ON ds.session_date = ts."Date"      -- D41
    LEFT JOIN {{ ref('fact_session_jc') }} fs ON ds.session_key = fs.session_key
    {% if is_incremental() %} WHERE ts."Id" BETWEEN {{ ga4_reload_start_date_id() }} AND {{ ga4_reload_end_date_id() }} {% endif %}
    GROUP BY ALL
)
SELECT "geo id", "channel id", "device id", session_date_id, <aggregates>
FROM session_level
GROUP BY ALL
```

#### Fields Included

**Keys:** `"geo id"` → `dim_ga4_geography`, `"channel id"` → `dim_ga4_channel`, `"device id"` → `dim_ga4_device`, `SESSION_DATE_ID` → `dim_marketing_date`.

**Measures:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `SESSION_COUNT` | DIM_SESSION_JC.SESSION_KEY | `COUNT(DISTINCT session_key)` (D44; legacy counted FACT_SESSION_JC keys) | NUMBER |
| `ENGAGED_SESSION` | IS_ENGAGED_SESSION | `COUNT(DISTINCT session_key)` where engaged | NUMBER |
| `COUNT_DISTINCT_USER` | USER_ID | `COUNT(DISTINCT user_id)` | NUMBER |
| `TOTAL_PAGE_VIEWS`, `LOGIN`, `WELCOME`, `PDP_VIEWS`, `SEARCH_RESULTS_VIEWS`, `VIEW_ITEM`, `SELECT_ITEM`, `ADD_TO_CART`, `REMOVE_FROM_CART`, `VIEW_CART`, `ADD_TO_FAVORITE`, `REMOVE_FROM_FAVORITE` | FACT_SESSION_JC (same-named columns) | `SUM()` | NUMBER |
| `NUMBER_OF_TRANSACTIONS`, `REVENUE`, `UNIT_COST`, `UNITS_SOLD` | — | Constant 0, deprecated (D45) | NUMBER |

---

#### Data Quality Checks

**Uniqueness:** 4-column natural key unique.
**Reconciliation:** `SUM(SESSION_COUNT)` per date = distinct sessions in `DIM_SESSION_JC` for that date.
**Business Logic:** `ENGAGED_SESSION ≤ SESSION_COUNT`.

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        alias='Fact Agg - Marketing Channel',
        tags=['fact', 'ga4', 'aggregate', 'jc']
    )
}}
```

---

## Model Dependencies

```
dim_session_jc, fact_session_jc
dim_marketing_date
    ↓
fact_ga4_marketing_channel_daily
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` (D56). It reads `int_product_attributes_jc__unioned` and `dim_marketing_date` as already built by the J.Crew and Shared jobs (D48, D50).

---

## Special Considerations

### 1. Load Window — Decision D40 (Δ)
Bounded reload of the last `ga4_reload_days` days (D61), as in [fact_ga4_session_item](fact_ga4_session_item.md) (consideration 1, D40).

### 2. Distinct Counts Are Not Additive — Decision
`SESSION_COUNT`, `ENGAGED_SESSION` and `COUNT_DISTINCT_USER` are kept at day × geo × channel × device. In `schema.yml` they are documented as **non-additive across days** (users) and across dimensions. The BI semantic layer defines user totals as `COUNT(DISTINCT)` on `fact_ga4_session_item`, not as a sum of this column.

### 3. Sessions Without a `FACT_SESSION_JC` Row — Decision D44 (Δ)
Sessions are counted from `ds.session_key` (`DIM_SESSION_JC`). Sessions missing from `FACT_SESSION_JC` now count, with zero engagement measures.

### 4. Placeholder Transaction Measures — Decision D45
Kept as constant 0 and marked `deprecated`. Channel revenue for sales reporting comes from `fact_transaction__jc` (same GA4 keys); see Future Enhancements.

### 5. Calendar and Key Change — Decisions D41 / D42
Uses `dim_marketing_date`. The new geo key requires a one-time `--full-refresh`.

---

## Future Enhancements
1. **Populate transaction measures** from `fact_transaction__jc` by session.
2. **Rebuild from `fact_ga4_session`** (session grain) so the daily aggregate becomes a simple rollup.
