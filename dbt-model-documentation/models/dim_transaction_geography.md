# Transaction Geography Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_transaction_geography` model in DBT, replacing `USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC` which rebuilds `rpt."Transaction - Geography Adhoc"`. The dimension maps US ZIP codes to DMA, state and country, from customer billing addresses (Digital) and physical store locations (Physical).

### Granularity

1 row per `"Zip"` (plus one all-NULL "unknown" row).

### Purpose

- **Geographic Analysis:** DMA / State / Country reporting of transactions
- **Unknown Member:** A NULL-zip row so facts with no address still join

---

## Model Architecture

```
Staging Layer
stg_cdp__jc_address, stg_cdp__mw_address
stg_cdp__jc_organization, stg_cdp__mw_organization
seed: zip_dma_cell                 (DS_DEV.JOAN.ZIP_DMA_CELL)
    ↓
dim_transaction_geography  (alias: rpt."Transaction - Geography Adhoc")
```

---

## Dimension Model

### dim_transaction_geography.sql

#### Purpose
Geography lookup joined to `fact_transaction."Hash Key - Geography"`.

#### Granularity
- One row per ZIP
- Primary Key: `ID` = `ABS(HASH(IFNULL("Zip", '')))`

#### Source Tables & Join Logic

```sql
-- Digital: customer addresses (US only) matched to DMA
SELECT l2.dma, a.zip, a.state, a.country, 'Digital' AS channel
FROM {{ ref('stg_cdp__jc_address') }} a          -- and stg_cdp__mw_address
JOIN {{ ref('zip_dma_cell') }} l2
  ON CASE WHEN a.country = 'US' THEN a.zip END = l2.zip
UNION
-- Physical: store ZIPs
SELECT l2.dma, l2.zip, os.state, os.country, 'Physical'
FROM {{ ref('zip_dma_cell') }} l2
JOIN {{ ref('stg_cdp__jc_organization') }} os   -- and MW
  ON l2.zip = os.zip AND os.type = 'Physical'
UNION
SELECT NULL, NULL, NULL, NULL, NULL                    -- unknown member
QUALIFY ROW_NUMBER() OVER (PARTITION BY "Zip" ORDER BY channel DESC) = 1   -- prefer Physical
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `ID` | Generated | `ABS(TO_NUMBER(HASH(IFNULL("Zip",''))))` | NUMBER (PK) | Geography hash key |
| `"DMA"` | ZIP_DMA_CELL.DMA | Passthrough | VARCHAR | Designated Market Area |
| `"Zip"` | ADDRESS.ZIP / ZIP_DMA_CELL.ZIP | US only | VARCHAR | ZIP code |
| `"State"` | ADDRESS.STATE / ORGANIZATIONSUMMARY.STATE | US only for addresses | VARCHAR | State |
| `"Country"` | ADDRESS.COUNTRY / ORGANIZATIONSUMMARY.COUNTRY | Passthrough | VARCHAR | Country |

---

#### Data Quality Checks

**Uniqueness:** `ID` and `"Zip"` unique.
**Referential Integrity:** `fact_transaction."Hash Key - Geography"` values exist in `ID`.
**Completeness:** Exactly one row with NULL `"Zip"`.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - Geography Adhoc',
        unique_key='ID',
        tags=['dimension', 'geography', 'shared']
    )
}}
```

---

## Model Dependencies

```
stg_cdp__jc_address / stg_cdp__mw_address
stg_cdp__jc_organization / stg_cdp__mw_organization
zip_dma_cell (seed)
    ↓
dim_transaction_geography
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_transaction_geography__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_transaction_geography__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_geography` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view. The view re-applies the per-ZIP rule (prefer Physical) across brands.

---

## Special Considerations

### 1. ZIP–DMA Reference — Decision D03
`DS_DEV.JOAN.ZIP_DMA_CELL` is copied once into the DBT seed `zip_dma_cell` (zip, dma). Both this model and `fact_transaction` use it.

### 2. ZIP Format — Decision D21 (Δ)
Staging normalizes ZIP to `LEFT(TRIM(zip), 5)` for addresses, organization summaries and the seed. ZIP+4 addresses now match a DMA. `"Hash Key - Geography"` in the fact uses the normalized ZIP, so the keys stay aligned.

### 3. One DMA per ZIP — Decision D21
The seed must be unique on ZIP (test **V4**). The `QUALIFY` stays only to prefer Physical over Digital rows.

---

## Future Enhancements
1. **Non-US geography:** Currently ZIP/State are NULL for non-US addresses.
2. **Simplify:** The address scan is only needed to discover ZIPs; a ZIP-only dimension built from `zip_dma_cell` (plus state lookup) would be equivalent and cheaper.
