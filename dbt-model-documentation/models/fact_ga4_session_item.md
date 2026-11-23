# GA4 Session Item Fact - DBT Model Design

## Overview

This document outlines the approach to building the `fact_ga4_session_item` model in DBT, replacing the first statement of `USP_POPULATE_GA4`, which incrementally reloads `rpt."fact GA4"`. The fact counts J.Crew GA4 product-interaction events (PDP views, add to cart, add to favorite, view item) per session and product.

### Granularity

1 row per `session_key` × product (`material_id` = product hash) × session date. Sessions with no item events have one row with NULL `material_id`.

### Purpose

- **Product Engagement Funnel:** PDP view → view item → add to favorite / cart by product
- **Session Context:** Geography, channel, device and engaged-session flag
- **Feeds** `fact_ga4_item_performance_daily` (view_item counts)

---

## Model Architecture

```
Staging Layer
dim_session_jc, fact_item_event_jc, fact_event_jc (load window)
dim_item_jc
stg_cdp__jc_product, __productcategoryxref, __productcategorysummary
dim_marketing_date
    ↓
int_ga4_items__mapped_to_products   (material_id → dim_marketing_product."ID", shared by GA4 facts)
    ↓
fact_ga4_session_item  (alias: rpt."fact GA4")  [incremental, delete+insert by date]
    ↓
fact_ga4_item_performance_daily
```

---

## Fact Model

### fact_ga4_session_item.sql

#### Purpose
Session × product engagement measures, joined to product and GA4 dimensions in BI.

#### Granularity
- Natural key: (`session_key`, `material_id`, `session_date_id`) — proposed surrogate `generate_surrogate_key([...])`
- Unique: one product hash per material (D14/D15).

#### Source Tables & Join Logic

```sql
FROM {{ ref('dim_session_jc') }} ds
JOIN {{ ref('dim_marketing_date') }} ts                                   -- D41
  ON ds.session_date = ts."Date"
{% if is_incremental() %}
 AND ts."Id" BETWEEN {{ ga4_reload_start_date_id() }} AND {{ ga4_reload_end_date_id() }}   -- D40
{% endif %}
LEFT JOIN {{ ref('fact_item_event_jc') }} fe ON ds.session_key = fe.session_key
LEFT JOIN {{ ref('int_ga4_items__mapped_to_products') }} di   ON fe.material_id = di.material_id
GROUP BY ALL
```

`int_ga4_items__mapped_to_products` = one row per GA4 `material_id` with its product hash from `int_product_attributes_jc__unioned` (primary category, filtered style match; D14/D15).

#### Fields Included

**Keys:**

| Column | Source | Logic | Type | FK to |
|---|---|---|---|---|
| `"geo id"` | DIM_SESSION_JC geo columns | `ga4_geo_key()` | NUMBER | `dim_ga4_geography` |
| `"channel id"` | session_source / medium / marketing_channel_source | `ga4_channel_key()` | NUMBER | `dim_ga4_channel` |
| `"device id"` | device, is_app | `ga4_device_key()` | NUMBER | `dim_ga4_device` |
| `SESSION_KEY` | DIM_SESSION_JC.SESSION_KEY | Passthrough | VARCHAR | — |
| `MATERIAL_ID` | Product hash | `int_ga4_items__mapped_to_products.id` (name kept for BI; it is **not** the raw material ID) | NUMBER | `dim_marketing_product."ID"` |
| `SESSION_DATE_ID` | dim_marketing_date."Id" | Session date key (D41) | NUMBER | `dim_marketing_date."Id"` |

**Flags & Measures:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `ENGAGED_SESSION_FLAG` | IS_ENGAGED_SESSION | TRUE → 1, else 0 | NUMBER |
| `PDP_VIEWS` | FACT_ITEM_EVENT_JC.IS_PDP_VIEW | `SUM(CASE WHEN TRUE THEN 1)` | NUMBER |
| `ADD_TO_FAVORITE` | IS_ADD_TO_FAVORITE | Count of TRUE | NUMBER |
| `ADD_TO_CART` | IS_ADD_TO_CART | Count of TRUE | NUMBER |
| `VIEW_ITEM` | EVENT_NAME | Count of `'view_item'` | NUMBER |
| `REVENUE`, `UNIT_SOLD`, `UNIT_COST`, `VIEW_CART` | — | Constant 0, deprecated (D45) | NUMBER |

---

#### Transformations

1. **Reload window** (D40, D61): `ga4_reload_start_date_id()` / `ga4_reload_end_date_id()` cover the last `var('ga4_reload_days', 5)` days through yesterday (legacy: dates of rows updated today).
2. **Two-level aggregation** — the procedure aggregates twice with identical keys; one `GROUP BY` is enough.

---

#### Data Quality Checks

**Uniqueness:** (`session_key`, `MATERIAL_ID`, `SESSION_DATE_ID`) unique.
**Referential Integrity:** `MATERIAL_ID` in `dim_marketing_product."ID"` (see consideration 3); GA4 keys in GA4 dims.
**Reconciliation:** `SUM(VIEW_ITEM)` per date = count of `view_item` events in `FACT_ITEM_EVENT_JC`.
**Freshness:** Max `SESSION_DATE_ID` ≥ yesterday.

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        alias='fact GA4',
        cluster_by=['session_date_id'],
        tags=['fact', 'ga4', 'web_analytics', 'jc']
    )
}}
```

`delete+insert` on `session_date_id` replaces every date present in the new batch. This matches the procedure's delete-then-insert by date, with no gap between the delete and insert ranges (consideration 1).

---

## Model Dependencies

```
dim_session_jc, fact_item_event_jc, fact_event_jc
int_ga4_items__mapped_to_products  (dim_item_jc + stg_cdp__jc_product*)
dim_marketing_date
    ↓
fact_ga4_session_item
    ↓
fact_ga4_item_performance_daily
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` (D56). It reads `int_product_attributes_jc__unioned` and `dim_marketing_date` as already built by the J.Crew and Shared jobs (D48, D50).

---

## Special Considerations

### 1. Reload Window (applies to all four GA4 facts) — Decision D40 (Δ)
**Legacy:** Deletes `start ≤ date ≤ end` but inserts every date `≥ start` (no upper bound), which duplicates already-loaded later dates. "Updated today" also skips anything changed on a day the job did not run.

**DBT (D40, D61):**
```sql
{% macro ga4_reload_start_date_id() %}
  -- GA4 lands ~2 days after the event and keeps updating for 3 more days (models/edw/staging/ga4/_src_ga4.yml)
  TO_NUMBER(TO_CHAR(DATEADD(day, -{{ var('ga4_reload_days', 5) }}, CURRENT_DATE()), 'YYYYMMDD'))
{% endmacro %}
{% macro ga4_reload_end_date_id() %}
  TO_NUMBER(TO_CHAR(DATEADD(day, -1, CURRENT_DATE()), 'YYYYMMDD'))
{% endmacro %}
```
- Both the select and the replacement use `start ≤ date ≤ end`; `delete+insert` on the date key replaces exactly those dates, so no duplicates are possible.
- The window covers GA4's documented late-arrival period, so it reloads the days the upstream GA4 marts can still change. Missed runs inside that window are recovered automatically. Longer gaps need a manual run with a larger `ga4_reload_days`.
- The upstream `fact_item_event_jc` / `fact_session_jc` (incremental in `models/edw/marts/ga4`) are built first by their own job.

### 2. Product Fan-out — Decision D14 (Δ)
`int_ga4_items__mapped_to_products` returns **one** product hash per `material_id`: primary category (D14) and the filtered style match (D15). Events are no longer counted once per category.

### 3. Product Key Alignment — Decision D15 (Δ)
GA4 facts and `dim_marketing_product` read the same `int_product_attributes_jc__unioned`, so every GA4 `MATERIAL_ID` exists in `dim_marketing_product`.

### 4. Calendar — Decision D41
`dim_marketing_date` replaces both TIMESUMMARY copies (legacy used the Madewell calendar here and the J.Crew calendar in the marketing channel fact).

### 5. Placeholder Measures — Decision D45
`REVENUE`, `UNIT_SOLD`, `UNIT_COST`, `VIEW_CART` stay as constant 0, because BI layouts reference them. They are marked `deprecated` in `schema.yml`. Populating them needs a session-to-transaction attribution rule (see Future Enhancements).

### 6. Key Change at Cut-over — Decision D42
The new geo key requires a one-time `--full-refresh` of this model from the GA4 source.

---

## Future Enhancements
1. **Item-event grain fact:** Keep raw `material_id` alongside the product hash.
2. **Madewell GA4:** Only `*_jc` GA4 tables are used; add MW if GA4 data exists.
