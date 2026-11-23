# Master Customer Key - DBT Model Design

## Overview

This document outlines the approach to building the `dim_master_customer_key` model in DBT, replacing `USP_POPULATE_MASTERCUSTOMER_IDS` which maintains `rpt.mastercustomer_ids`. The model assigns a stable integer surrogate key (`"Customer Id"`) to every master customer across both CDP instances (Madewell and J.Crew/Factory).

### Granularity

1 row per `mastercustomerid` + `"Source"` (1 = Madewell / `CDP`, 2 = JCFA / `CDP_JC`).

### Purpose

- **Cross-brand Key:** One integer key space covering both CDPs (MASTERCUSTOMERID values may overlap across CDPs)
- **Stable Surrogate:** Keys never change once assigned; new customers are appended
- **Shared Dimension:** Used as `MASTERCUSTOMERKEY` / `"Master Customer Key"` by customer and transaction models

---

## Model Architecture

```
Staging Layer
int_customers_mw__enriched   (CDP.PUBLIC.CUSTOMERSUMMARY)     → Source = 1
int_customers_jc__enriched   (CDP_JC.PUBLIC.CUSTOMERSUMMARY)  → Source = 2
    ↓
dim_master_customer_key  (alias: rpt.mastercustomer_ids)  [incremental]
```

---

## Dimension Model

### dim_master_customer_key.sql

#### Purpose
Key-assignment table. Existing keys are preserved; unseen (`mastercustomerid`, `"Source"`) pairs receive `MAX("Customer Id") + DENSE_RANK()`.

#### Granularity
- **One row per mastercustomerid per Source**
- Primary Key: `"Customer Id"`; Natural Key: (`mastercustomerid`, `"Source"`)

#### Source Tables & Join Logic

```sql
WITH src AS (
    SELECT mastercustomerid, 1 AS "Source" FROM {{ ref('int_customers_mw__enriched') }}
    UNION
    SELECT mastercustomerid, 2 AS "Source" FROM {{ ref('int_customers_jc__enriched') }}
)
SELECT src.*,
       {% if is_incremental() %}(SELECT COALESCE(MAX("Customer Id"),0) FROM {{ this }}) + {% endif %}
       DENSE_RANK() OVER (ORDER BY mastercustomerid, "Source") AS "Customer Id"
FROM src
{% if is_incremental() %}
WHERE NOT EXISTS (SELECT 1 FROM {{ this }} t
                  WHERE t.mastercustomerid = src.mastercustomerid AND t."Source" = src."Source")
{% endif %}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `mastercustomerid` | CUSTOMERSUMMARY.MASTERCUSTOMERID | Passthrough | VARCHAR | CDP master customer ID (natural key) |
| `"Source"` | Generated | 1 = CDP (MW), 2 = CDP_JC (JCFA) | INT | CDP instance |
| `"Customer Id"` | Generated | Max existing key + `DENSE_RANK()` over new rows | INT (PK) | Stable integer surrogate key |

---

#### Data Quality Checks

**Uniqueness:** `"Customer Id"` unique; (`mastercustomerid`, `"Source"`) unique (`dbt_utils.unique_combination_of_columns`).
**Completeness:** No nulls in any column; every CUSTOMERSUMMARY row in both CDPs has a key.
**Stability:** Row count never decreases between runs (keys must not be deleted).

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        alias='mastercustomer_ids',
        unique_key=['mastercustomerid', '"Source"'],
        full_refresh=false,
        tags=['dimension', 'customer', 'shared', 'key_map']
    )
}}
```

`full_refresh=false` protects existing keys from being renumbered by an accidental `--full-refresh`.

---

## Model Dependencies

```
int_customers_mw__enriched
int_customers_jc__enriched
    ↓
dim_master_customer_key
    ↓
dim_customer (JCFA + MW), fact_transaction (JCFA + MW)
```

---

## Refresh Pipeline (D48)

**Shared persisted-key table** in `PROD_DATASTORE.MARKETING`, built by **both** brand pipelines (D49):

| Pipeline | Behavior |
|---|---|
| Madewell (`refresh_scope: mw`) | Scans only Madewell sources; `merge` on the natural key; new IDs from `seq_dim_master_customer_key` |
| Passport (`refresh_scope: jc`) | Scans only JCFA sources; same merge and sequence |

Existing rows keep their IDs. The sequence keeps new IDs unique even if both pipelines run at once, and the natural-key uniqueness test fails the job if two runs race on the same new key. IDs may have gaps.

---

## Special Considerations

### 1. Key Stability
**Current Approach:** Persistent key table with append-only increments — keys depend on load history, so the table cannot be rebuilt from source without renumbering.
- Initial migration must **seed the DBT model from the existing `rpt.mastercustomer_ids`** to preserve the keys BI already uses.

- **Decision D05:** First DBT run creates the model as a clone of the legacy table; `full_refresh=false` thereafter.

### 2. Merged / Deleted Master Customers — Decision
Keys are never deleted (BI history may reference them). A companion view `dim_master_customer_key_status` adds `is_active_in_cdp` (key still present in CUSTOMERSUMMARY) without touching the append-only table.

### 3. Key Type — Decision D06
Keep the integer key; BI relationships depend on it. No hash replacement.

---

## Future Enhancements
1. **Hash key option:** `dbt_utils.generate_surrogate_key(['mastercustomerid','"Source"'])` would make the model rebuildable — only if BI can tolerate a one-time key change.
