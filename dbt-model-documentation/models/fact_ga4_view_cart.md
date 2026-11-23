# GA4 View Cart Fact - DBT Model Design

## Overview

This document outlines the approach to building the `fact_ga4_view_cart` model in DBT, replacing the fourth statement of `USP_POPULATE_GA4`, which incrementally reloads `rpt."fact GA4 View Cart"`. The fact records each J.Crew GA4 `view_cart` event, with the products in the cart where GA4 captured item detail.

### Granularity

1 row per `view_cart` event (`EVENT_KEY`) × product. Events without item detail have one row with NULL `MATERIAL_ID`.

### Purpose

- **Cart Views:** Count cart views by geography, channel, device, date
- **Cart Composition:** Which products were in viewed carts

---

## Model Architecture

```
Staging Layer
dim_session_jc
fact_item_event_jc   (view_cart with items)
fact_event_jc        (view_cart without items)
int_ga4_items__mapped_to_products     (one product hash per material, D14/D15)
dim_marketing_date
    ↓
fact_ga4_view_cart  (alias: rpt."fact GA4 View Cart")  [incremental, delete+insert by date]
```

---

## Fact Model

### fact_ga4_view_cart.sql

#### Granularity
- Natural key: (`EVENT_KEY`, `MATERIAL_ID`)

#### Source Tables & Join Logic

```sql
-- Part 1: view_cart events with items
FROM {{ ref('dim_session_jc') }} ds
JOIN {{ ref('dim_marketing_date') }} ts ON ds.session_date = ts."Date"            -- D41
 AND ts."Id" BETWEEN {{ ga4_reload_start_date_id() }} AND {{ ga4_reload_end_date_id() }}   -- D40
JOIN {{ ref('fact_item_event_jc') }} fe
  ON ds.session_key = fe.session_key AND fe.event_name = 'view_cart'
LEFT JOIN {{ ref('int_ga4_items__mapped_to_products') }} di ON fe.material_id = di.material_id

UNION ALL

-- Part 2: view_cart events with no item rows (material_id NULL)
FROM ds
JOIN {{ ref('dim_marketing_date') }} ts ...   -- same date + window filter
JOIN {{ ref('fact_event_jc') }} fe
  ON ds.session_key = fe.session_key AND fe.event_name = 'view_cart'
WHERE NOT EXISTS (SELECT 1 FROM fact_item_event_jc i
                  WHERE i.session_key = fe.session_key AND i.event_key = fe.event_key
                    AND i.event_name = 'view_cart')
```

#### Fields Included

| Column | Source | Logic | Type | FK to |
|---|---|---|---|---|
| `"geo id"` | DIM_SESSION_JC | `ga4_geo_key()` | NUMBER | `dim_ga4_geography` |
| `"channel id"` | DIM_SESSION_JC | `ga4_channel_key()` | NUMBER | `dim_ga4_channel` |
| `"device id"` | DIM_SESSION_JC | `ga4_device_key()` | NUMBER | `dim_ga4_device` |
| `MATERIAL_ID` | Product hash | `int_ga4_items__mapped_to_products.id`; NULL for Part 2 | NUMBER | `dim_marketing_product."ID"` |
| `SESSION_DATE_ID` | dim_marketing_date."Id" | Session date key | NUMBER | `dim_marketing_date."Id"` |
| `EVENT_KEY` | FACT_ITEM_EVENT_JC / FACT_EVENT_JC.EVENT_KEY | Passthrough | VARCHAR | — |

---

#### Data Quality Checks

**Uniqueness:** (`EVENT_KEY`, `MATERIAL_ID`) unique.
**Completeness:** Every `view_cart` event in `FACT_EVENT_JC` in the window appears at least once.
**Business Logic:** `COUNT(DISTINCT EVENT_KEY)` = total cart views. Row count overstates cart views because of the item grain.

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='session_date_id',
        alias='fact GA4 View Cart',
        tags=['fact', 'ga4', 'cart', 'jc']
    )
}}
```

---

## Model Dependencies

```
dim_session_jc, fact_item_event_jc, fact_event_jc
int_ga4_items__mapped_to_products, dim_marketing_date
    ↓
fact_ga4_view_cart
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` (D56). It reads `int_product_attributes_jc__unioned` and `dim_marketing_date` as already built by the J.Crew and Shared jobs (D48, D50).

---

## Special Considerations

### 1. Dead Code Removed — Decision D47
The unused CTEs `cte` (sessions with transactions) and `dim_marketing_product` are not migrated.

### 2. Product Fan-out — Decision D14 (Δ)
`int_ga4_items__mapped_to_products` returns one product hash per material, so each event-product appears once.

### 3. Events Without Items — Decision D47
The legacy `EXCEPT`, which filtered each table on its own `event_date`, is replaced by `NOT EXISTS` on (`session_key`, `event_key`), so events are classified correctly across date boundaries.

### 4. Load Window and Key Change — Decisions D40 / D42
Bounded reload of the last `ga4_reload_days` days (D61), as in [fact_ga4_session_item](fact_ga4_session_item.md) (consideration 1, D40). The new geo key requires a one-time `--full-refresh`.

---

## Future Enhancements
1. **Merge into a GA4 event fact:** One `fact_ga4_item_event` with event name would cover view cart, add to cart and view item.
