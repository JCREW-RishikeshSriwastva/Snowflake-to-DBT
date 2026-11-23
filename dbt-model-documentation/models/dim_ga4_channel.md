# GA4 Session Channel Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_ga4_channel` model in DBT, replacing the `rpt."Dim Channel"` statement in `USP_POPULATE_GA4`. The dimension lists the GA4 session source / medium / last-touch channel of J.Crew sessions.

Not to be confused with [dim_ga_channel](dim_ga_channel.md) (`RPT."GA CHANNEL"`), which classifies **CDP transaction** last-touch attributes.

### Granularity

1 row per distinct (`session_source`, `session_medium`, `marketing_channel_source`).

### Purpose

- **Session Acquisition:** Source / medium / channel analysis of GA4 sessions
- **Shared Key:** `id` is the `"channel id"` on the GA4 facts and `fact_transaction__jc`

---

## Model Architecture

```
Staging Layer
dim_session_jc   (PROD_DATASTORE.GA4.DIM_SESSION_JC)
    ↓
dim_ga4_channel  (alias: rpt."Dim Channel")
```

---

## Dimension Model

### dim_ga4_channel.sql

#### Granularity
- Primary Key: `id` = `{{ ga4_channel_key() }}`

#### Source Tables & Join Logic

```sql
SELECT DISTINCT session_source, session_medium, marketing_channel_source,
       {{ ga4_channel_key() }} AS id
FROM {{ ref('dim_session_jc') }}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `id` | Generated | `ABS(TO_NUMBER(HASH(IFNULL(session_source,''), IFNULL(session_medium,''), IFNULL(marketing_channel_source,''))))` | NUMBER (PK) | Channel key |
| `"GA: Session Source"` | DIM_SESSION_JC.SESSION_SOURCE | Passthrough | VARCHAR | e.g. google |
| `"GA: Session Medium"` | SESSION_MEDIUM | Passthrough | VARCHAR | e.g. cpc |
| `"GA: Session Last Touch Channel"` | MARKETING_CHANNEL_SOURCE | Passthrough | VARCHAR | Last-touch channel |

---

#### Data Quality Checks

**Uniqueness:** `id` unique. The dimension groups on coalesced values, with NULL displayed as `'(not set)'` (D43).
**Referential Integrity:** Every `"channel id"` in the facts exists.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Dim Channel',
        unique_key='id',
        tags=['dimension', 'ga4', 'marketing_channel', 'jc']
    )
}}
```

---

## Model Dependencies

```
dim_session_jc
    ↓
dim_ga4_channel  ←  fact_ga4_*, fact_transaction__jc ("channel id")
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` and reads `dim_session_jc` from it (D48, D56).

---

## Special Considerations

### 1. Two Channel Taxonomies — Decision
Both stay, with defined scopes:
- `dim_ga4_channel` is for **web/app traffic** reporting (GA4 facts).
- `dim_ga_channel` is for **sales attribution** (`fact_transaction."Channel Key"`).
`fact_transaction__jc` carries both keys. Model descriptions in `schema.yml` state the scope so report authors pick the right one.

### 2. NULL vs Empty — Decision D43
NULL and `''` share a key, so the dimension shows `'(not set)'` for both.

---

## Future Enhancements
1. **Channel grouping:** Map GA4 source/medium to the same Channel / Channel Type hierarchy as `dim_ga_channel` using `classify_marketing_channel()` or a seed.
