# GA4 Geography Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_ga4_geography` model in DBT, replacing the `rpt."Dim Geographic"` statement in `USP_POPULATE_GA4`. The dimension lists the IP-based geography of J.Crew GA4 web/app sessions.

### Granularity

1 row per distinct (`geo_city`, `geo_metro`, `geo_region`, `geo_country`, `geo_continent`).

### Purpose

- **Digital Geography:** City / metro / region / country / continent of GA4 sessions
- **Shared Key:** `id` is the `"geo id"` on `fact_ga4_session_item`, `fact_ga4_marketing_channel_daily`, `fact_ga4_view_cart` and `fact_transaction__jc`

---

## Model Architecture

```
Staging Layer
dim_session_jc   (PROD_DATASTORE.GA4.DIM_SESSION_JC)
    ↓
dim_ga4_geography  (alias: rpt."Dim Geographic")
```

---

## Dimension Model

### dim_ga4_geography.sql

#### Granularity
- Primary Key: `id` = `{{ ga4_geo_key() }}`

#### Source Tables & Join Logic

```sql
SELECT DISTINCT geo_city, geo_metro, geo_region, geo_country, geo_continent,
       {{ ga4_geo_key() }} AS id
FROM {{ ref('dim_session_jc') }}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `id` | Generated | `ABS(TO_NUMBER(HASH(IFNULL(geo_city,''), IFNULL(geo_metro,''), IFNULL(geo_region,''), IFNULL(geo_country,''), IFNULL(geo_continent,''))))` (D42; legacy concatenated without separator) | NUMBER (PK) | Geography key |
| `"GA: City(IP)"` | DIM_SESSION_JC.GEO_CITY | Passthrough | VARCHAR | City |
| `"GA: Metro(IP)"` | GEO_METRO | Passthrough | VARCHAR | Metro / DMA |
| `"GA: Region(IP)"` | GEO_REGION | Passthrough | VARCHAR | Region / state |
| `"GA: Country(IP)"` | GEO_COUNTRY | Passthrough | VARCHAR | Country |
| `"GA: Continent(IP)"` | GEO_CONTINENT | Passthrough | VARCHAR | Continent |

---

#### Data Quality Checks

**Uniqueness:** `id` unique (D42, D43).
**Referential Integrity:** Every `"geo id"` in the GA4 facts and `fact_transaction__jc` exists in `id`.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Dim Geographic',
        unique_key='id',
        tags=['dimension', 'ga4', 'geography', 'jc']
    )
}}
```

---

## Model Dependencies

```
dim_session_jc
    ↓
dim_ga4_geography  ←  fact_ga4_*, fact_transaction__jc ("geo id")
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` and reads `dim_session_jc` from it (D48, D56).

---

## Special Considerations

### 1. Separator-safe Key — Decision D42 (Δ keys)
The legacy key concatenates the five values **without a delimiter**, so different combinations can produce the same key (city `"New York"` + metro `""` vs city `"New"` + metro `"York"`). The DBT key uses multi-argument `HASH`, as the channel and device keys already do:
```sql
ABS(TO_NUMBER(HASH(IFNULL(geo_city,''), IFNULL(geo_metro,''), IFNULL(geo_region,''),
                   IFNULL(geo_country,''), IFNULL(geo_continent,''))))
```
**Cut-over:** The key changes in the dimension, all four GA4 facts and `fact_transaction__jc` in the **same release**. GA4 facts get a one-time `--full-refresh` from the GA4 source; `fact_transaction__jc` is a full rebuild anyway. BI only joins on the key, so no report changes are needed.

### 2. NULL vs Empty — Decision D43
NULL and `''` produce the same key. The dimension groups on the coalesced values and shows NULL as `'(not set)'`, so there is one row per key.

### 3. Key Macro
`ga4_geo_key()` is implemented once and used by this dimension, the GA4 facts and `int_ga4_sessions__joined_to_transactions`. The legacy code had 6 copies.

---

## Future Enhancements
1. **Link to DMA:** Map `geo_metro` to the CDP DMA used in `dim_transaction_geography`, so digital and billing geography can be compared.
