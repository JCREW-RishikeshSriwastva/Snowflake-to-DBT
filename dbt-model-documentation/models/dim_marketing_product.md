# Product Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_marketing_product` model in DBT, replacing `USP_POPULATE_PRODUCT_ADHOC` which rebuilds `rpt."Product"`. The dimension holds J.Crew / Factory product style attributes and category hierarchy, keyed by a hash of all attributes so that it matches the `"Product ID"` computed in the transaction fact.

### Granularity

1 row per distinct combination of product attributes (style, color, image, category levels). Not one row per SKU.

### Purpose

- **Product Attributes:** Construction, label, fit, occasion, pattern, price position, sustainability
- **Category Hierarchy:** Level 1–5 category names
- **GA4 Gap Fill:** Includes styles that exist in GA4 but are missing in CDP

---

## Model Architecture

```
Staging Layer
stg_cdp__jc_product            (CDP_JC.PUBLIC.PRODUCTSUMMARY)
stg_cdp__jc_product_category       (CDP_JC.PUBLIC.PRODUCTCATEGORYXREF)
stg_cdp__jc_product_category    (CDP_JC.PUBLIC.PRODUCTCATEGORYSUMMARY)
dim_item_jc                  (PROD_DATASTORE.GA4.DIM_ITEM_JC)
stg_cdp__mw_product, __productcategoryxref, __productcategorysummary   (D13)
    ↓
int_product_categories__ranked_primary (D14)
    ↓
int_product_attributes_{jc,mw} (D15; shared with fact_transaction and fact_ga4_*)
    ↓
dim_marketing_product  (alias: rpt."Product")
```

---

## Dimension Model

### dim_marketing_product.sql

#### Purpose
Product style dimension joined to `fact_transaction` on `"ID"` = `"Product ID"`.

#### Granularity
- One row per attribute combination
- Primary Key: `"ID"` = `ABS(HASH(<all attributes>))`

#### Source Tables & Join Logic

```sql
-- ga_item = DISTINCT material_id, division_name, style_id, is_missing_in_cdp
--           FROM dim_item_jc WHERE material_id LIKE '%' || style_id || '%'

-- Part 1: all CDP products
FROM {{ ref('stg_cdp__jc_product') }} p
LEFT JOIN ga_item g                ON p.id = g.material_id
LEFT JOIN {{ ref('stg_cdp__jc_product_category') }} px  ON px.productid = p.id
LEFT JOIN {{ ref('stg_cdp__jc_product_category') }} pcs ON pcs.id = px.productcategoryid

UNION

-- Part 2: GA4 items not in CDP (D15: no longer limited to is_missing_in_cdp = TRUE)
FROM ga_item g
WHERE NOT EXISTS (SELECT 1 FROM stg_cdp__jc_product p WHERE p.id = g.material_id)

-- Part 3: Madewell products (D13)
FROM {{ ref('stg_cdp__mw_product') }} ...
```

In the DBT model, the category joins above are replaced by `int_product_categories__ranked_primary` (one category per product, D14). All three parts are read from `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed`.

#### Fields Included

**Keys & Identifiers:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"ID"` | Generated | `ABS(TO_NUMBER(HASH(parent_id \| construction \| label \| marketplace \| fit \| occasion \| pattern \| price_position \| BRANDNAME \| description \| sustainability \| color \| imageurl \| level1..5)))` | NUMBER (PK) | Attribute hash key |
| `"Parent Product Id"` | PRODUCTSUMMARY.PARENTPRODUCTID / GA4.style_id | `COALESCE(PARENTPRODUCTID, style_id)` | VARCHAR | Style ID |
| `"Style ID - Name"` | Derived | `CONCAT("Parent Product Id", ' - ', DESCRIPTION)` | VARCHAR | Display label |

**Product Attributes:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"Construction"` | C_CONSTRUCTION | Passthrough | VARCHAR |
| `"Label"` | C_LABEL | Passthrough | VARCHAR |
| `"Marketplace Flag"` | C_MARKETPLACEFLAG | `'T'` → Yes, else No | VARCHAR |
| `"Merchandise Fit"` | C_MERCHFIT | Passthrough | VARCHAR |
| `"Occasion"` | C_OCCASION | Passthrough | VARCHAR |
| `"Pattern"` | C_PATTERN | Passthrough | VARCHAR |
| `"Price Position"` | C_PRICEPOSITION | Passthrough | VARCHAR |
| `"Brand"` | BRANDNAME | JCREW → J.Crew, FACTORY → Factory; MW branch → Madewell (D13) | VARCHAR |
| `"Product Style"` | DESCRIPTION | Passthrough | VARCHAR |
| `"Sustainability"` | C_SUSTAINABILITY | Passthrough | VARCHAR |
| `"Color ID"` | COLOR | Passthrough | VARCHAR |
| `"Style Image"` | IMAGEURL | Passthrough | VARCHAR |

**Category Hierarchy:** `"Level 1"` … `"Level 5"` ← `PRODUCTCATEGORYSUMMARY.LEVEL1NAME` … `LEVEL5NAME`.

---

#### Transformations

1. **Attribute hash key** — `"Product ID"` in `fact_transaction` and `MATERIAL_ID` in the GA4 facts must be computed with the **exact same expression**. All of them read it from `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` (D15). Implement once as macro `product_hash_key()` (or in `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed`) and reuse.
2. **GA4 style fallback** — `COALESCE(PARENTPRODUCTID, style_id)`.

---

#### Data Quality Checks

**Uniqueness:** `"ID"` unique (`DISTINCT` + hash; hash collisions possible but unlikely).
**Referential Integrity:** All `fact_transaction."Product ID"` (JCFA and MW) and GA4 `MATERIAL_ID` values exist in `dim_marketing_product`.
**Completeness:** Monitor null rate for `"Parent Product Id"` and `"Level 1"`.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Product',
        unique_key='"ID"',
        tags=['dimension', 'product', 'jc']
    )
}}
```

---

## Model Dependencies

```
stg_cdp__jc_product
stg_cdp__jc_product_category
stg_cdp__jc_product_category
dim_item_jc
    ↓
dim_marketing_product  ←→  fact_transaction ("Product ID")
             ←→  fact_ga4_session_item, fact_ga4_item_performance_daily, fact_ga4_view_cart (MATERIAL_ID)
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_marketing_product__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_marketing_product__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_marketing_product` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view. `dim_marketing_product__jc` includes the GA4 items (from `int_product_attributes_jc__unioned`, D50).

---

## Special Considerations

### 1. Madewell Products — Decision D13 (Schema)
`dim_marketing_product` adds a third `UNION ALL` branch from `stg_cdp__mw_product` + MW category tables, with `"Brand"` = `'Madewell'`. It is keyed by the same `product_hash_key()` call `fact_transaction__mw` uses (no GA4 style fallback), so MW `"Product ID"`s resolve.

### 2. Primary Category — Decision D14 (Δ)
`int_product_categories__ranked_primary` picks **one** category per product: the category with the most populated levels (level5 → level1), with ties broken by the lowest `PRODUCTCATEGORYID`. `dim_marketing_product`, `fact_transaction` and the GA4 facts all join through it, so category fan-out (duplicated measures) is removed.

### 3. One Attribute Source — Decision D15 (Δ)
`int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` maps every source product / GA4 material to its attribute set and hash. It is the only input to `dim_marketing_product` and to every fact's product key:
- GA4 style fallback always uses the filtered match `material_id LIKE '%' || style_id || '%'`.
- All GA4 items absent from CDP are included (the legacy logic included only `is_missing_in_cdp = TRUE`).

### 4. Hash Key Design — Decision D06
The attribute hash is kept for BI compatibility; keys move when attributes change, as today (full rebuild).

---

## Future Enhancements
1. **Natural key:** Use product ID as key instead of attribute hash once BI can switch.
2. **SCD Type 2:** If attribute history is needed.
