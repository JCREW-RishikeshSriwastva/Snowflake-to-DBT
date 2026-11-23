# GA4 Item Performance Daily Fact - DBT Model Design

## Overview

This document outlines the approach to building the `fact_ga4_item_performance_daily` model in DBT, replacing the third statement of `USP_POPULATE_GA4`, which incrementally reloads `rpt."Fact Agg - Item Performance"`. The fact gives daily product-level engagement (cart additions, PDP views, wishlist adds, item views) for J.Crew GA4.

### Granularity

1 row per product (`MATERIAL_ID` = product hash) × `EVENT_DATE_ID`.

### Purpose

- **Product Performance:** Daily cart / PDP / wishlist / view-item counts per product style
- **Merchandising Analysis** by product attributes via `dim_marketing_product`

---

## Model Architecture

```
Staging Layer
item_performance_jc       (PROD_DATASTORE.GA4.ITEM_PERFORMANCE_JC)
int_product_attributes_jc__unioned            (D15; primary category D14)
dim_marketing_date
fact_ga4_session_item               (view_item counts)
    ↓
fact_ga4_item_performance_daily  (alias: rpt."Fact Agg - Item Performance")  [incremental, delete+insert by date]
```

---

## Fact Model

### fact_ga4_item_performance_daily.sql

#### Granularity
- Natural key: (`MATERIAL_ID`, `EVENT_DATE_ID`)

#### Source Tables & Join Logic

```sql
-- Part 1: GA4 item performance
SELECT pa.product_hash AS material_id,                                  -- D46: from int_product_attributes_jc__unioned
       ts."Id" AS event_date_id,
       SUM(cart_additions), SUM(pdp_views), SUM(wishlist_adds), 0 AS view_item
FROM {{ ref('item_performance_jc') }} ip
JOIN {{ ref('dim_marketing_date') }} ts ON ip.event_date = ts."Date"                 -- D41
LEFT JOIN {{ ref('int_product_attributes_jc__unioned') }} pa ON pa.material_id = ip.material_id
WHERE ts."Id" BETWEEN {{ ga4_reload_start_date_id() }} AND {{ ga4_reload_end_date_id() }}   -- D40 (incremental only)
GROUP BY ALL

UNION ALL

-- Part 2: view_item from the session item fact
SELECT material_id, session_date_id, 0, 0, 0, SUM(view_item)
FROM {{ ref('fact_ga4_session_item') }}
WHERE session_date_id BETWEEN {{ ga4_reload_start_date_id() }} AND {{ ga4_reload_end_date_id() }}   -- D40
GROUP BY ALL
-- then GROUP BY material_id, event_date_id over both parts
```

#### Fields Included

| Column | Source | Logic | Type | FK / Description |
|---|---|---|---|---|
| `MATERIAL_ID` | Product hash | `int_product_attributes_jc__unioned.product_hash` (D46) | NUMBER | `dim_marketing_product."ID"` |
| `EVENT_DATE_ID` | dim_marketing_date."Id" | Event date key | NUMBER | `dim_marketing_date."Id"` |
| `CART_ADDITIONS` | ITEM_PERFORMANCE_JC.CART_ADDITIONS | `SUM` | NUMBER | Add-to-cart count |
| `PDP_VIEWS` | ITEM_PERFORMANCE_JC.PDP_VIEWS | `SUM` | NUMBER | Product page views |
| `WISHLIST_ADDS` | ITEM_PERFORMANCE_JC.WISHLIST_ADDS | `SUM` | NUMBER | Wishlist adds |
| `VIEW_ITEM` | fact GA4.VIEW_ITEM | `SUM` | NUMBER | view_item events |
| `UNITS_SOLD`, `REVENUE`, `COST` | — | Constant 0, deprecated (D45) | NUMBER | Placeholders |

---

#### Data Quality Checks

**Uniqueness:** (`MATERIAL_ID`, `EVENT_DATE_ID`) unique.
**Reconciliation:** `SUM(PDP_VIEWS)` per date = `ITEM_PERFORMANCE_JC` total (exact: one product hash per material, D14).
**Referential Integrity:** `MATERIAL_ID` exists in `dim_marketing_product`.

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='event_date_id',
        alias='Fact Agg - Item Performance',
        tags=['fact', 'ga4', 'aggregate', 'product', 'jc']
    )
}}
```

---

## Model Dependencies

```
item_performance_jc
int_product_attributes_jc__unioned, dim_marketing_date
fact_ga4_session_item
    ↓
fact_ga4_item_performance_daily
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` (D56). It reads `int_product_attributes_jc__unioned` and `dim_marketing_date` as already built by the J.Crew and Shared jobs (D48, D50).

---

## Special Considerations

### 1. Style Fallback and Unused Join — Decision D46 (Δ keys)
The product key comes from `int_product_attributes_jc__unioned` (D15), keyed on `material_id`. That removes both the legacy reliance on `ip.style_id` and the unused `dim_item_jc` join (`ct`). Keys now match `dim_marketing_product` and `fact_ga4_session_item`.

### 2. Category Fan-out — Decision D14 (Δ)
One primary category per product, so each item-day is counted once.

### 3. UNION ALL — Decision D47
Parts are combined with `UNION ALL` before the final aggregation.

### 4. Ordering Dependency
Part 2 reads `ref('fact_ga4_session_item')`; DBT runs it first.

### 5. Load Window — Decision D40 (Δ)
Both parts are bounded to the same reload window as [fact_ga4_session_item](fact_ga4_session_item.md) (consideration 1, D40). Legacy Part 2 had no upper bound.

### 6. Placeholder Measures — Decision D45
`UNITS_SOLD`, `REVENUE`, `COST` stay 0 and are marked deprecated.

---

## Future Enhancements
1. **Sales measures:** Populate units / revenue / cost from `fact_transaction__jc` by product and date.
