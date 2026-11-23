# GA4 Device Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_ga4_device` model in DBT, replacing the `rpt."Dim Device"` statement in `USP_POPULATE_GA4`. The dimension lists device type and platform (App / Web) of J.Crew GA4 sessions.

### Granularity

1 row per distinct (`device`, platform).

### Purpose

- **Device Analysis:** Desktop / mobile / tablet × App / Web
- **Shared Key:** `id` is the `"device id"` on the GA4 facts and `fact_transaction__jc`

---

## Model Architecture

```
Staging Layer
dim_session_jc   (PROD_DATASTORE.GA4.DIM_SESSION_JC)
    ↓
dim_ga4_device  (alias: rpt."Dim Device")
```

---

## Dimension Model

### dim_ga4_device.sql

#### Granularity
- Primary Key: `id` = `{{ ga4_device_key() }}`

#### Source Tables & Join Logic

```sql
SELECT DISTINCT device,
       CASE WHEN is_app = TRUE THEN 'App' ELSE 'Web' END AS platform,
       {{ ga4_device_key() }} AS id
FROM {{ ref('dim_session_jc') }}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `id` | Generated | `ABS(TO_NUMBER(HASH(IFNULL(device,''), IFNULL(platform,''))))` | NUMBER (PK) | Device key |
| `"GA: Device Type"` | DIM_SESSION_JC.DEVICE | Passthrough | VARCHAR | Device category |
| `"GA: Platform"` | DIM_SESSION_JC.IS_APP | `TRUE` → App, else Web | VARCHAR | Platform |

---

#### Data Quality Checks

**Uniqueness:** `id` unique; NULL device shown as `'(not set)'` (D43).
**Accepted Values:** `"GA: Platform"` in (App, Web).

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Dim Device',
        unique_key='id',
        tags=['dimension', 'ga4', 'device', 'jc']
    )
}}
```

---

## Model Dependencies

```
dim_session_jc
    ↓
dim_ga4_device  ←  fact_ga4_*, fact_transaction__jc ("device id")
```

---

## Refresh Pipeline (D48)

Built by the **Marketing – GA4** job only (`PROD_DATASTORE.MARKETING`, table; single source, so no union view). The job runs after the existing dbt-main build of `models/edw/marts/ga4` and reads `dim_session_jc` from it (D48, D56).

---

## Special Considerations

### 1. NULL `is_app` — Decision
Kept as Web. That is the legacy behavior, and the key includes the platform label, so changing it would move keys. A test (warn) monitors the NULL `is_app` rate.

---

## Future Enhancements
1. **Seed-based dimension:** The value set is small and stable; a seed of device × platform would remove the full session scan.
