# Transaction Status Type (Brand) Dimension - DBT Model Design

## Overview

This document outlines the new `dim_transaction_status_type_brand` model. It does not replace an existing table. It supplies the dimension that two transaction-fact hash keys need, which no supplied procedure creates (decision **D20**):

- JCFA `fact_transaction."Hash Key - Status Type"` — portfolio (JCFA), J.Crew and Factory status of the transaction
- MW `fact_transaction."HASHKEY_StatusType MW"` — Madewell status; `Adhoc_Transaction_MW`'s return message names this table `RPT."Transaction - Status_Type MW"` but never creates it

### Granularity

1 row per distinct status combination per brand group.

### Purpose

- **Brand-level Lifecycle:** New / Continuing / Reactivated status split by J.Crew vs Factory vs total JCFA, and for Madewell

---

## Model Architecture

```
Staging Layer
int_transactions_jc__enriched, stg_cdp__jc_organization
int_transactions_mw__enriched
    ↓
dim_transaction_status_type_brand  (alias: RPT."Transaction - Status_Type MW")
```

The alias reuses the name the MW procedure's return message already announces, so no new name has to be agreed.

---

## Dimension Model

### dim_transaction_status_type_brand.sql

#### Granularity
- Primary Key: `"Hash Key - Status Type"`. Expressions are identical to the facts (D06):
  - JCFA: `hash_key([jcfa_status, jc_status, fa_status])`
  - MW: `hash_key(['MW', C_STATUSTYPE])`

#### Source Tables & Join Logic

```sql
-- JCFA
SELECT DISTINCT
    'JCFA' AS "Brand Group",
    t.c_statustype AS "JCFA Status",
    IFF(os.level1code = 'JC', t.c_statustypebrand, NULL) AS "J.Crew Status",
    IFF(os.level1code = 'FA', t.c_statustypebrand, NULL) AS "Factory Status",
    NULL AS "Madewell Status",
    {{ hash_key(['"JCFA Status"', '"J.Crew Status"', '"Factory Status"']) }} AS "Hash Key - Status Type"
FROM {{ ref('int_transactions_jc__enriched') }} t
LEFT JOIN {{ ref('stg_cdp__jc_organization') }} os ON os.id = t.organizationid

UNION ALL

-- MW
SELECT DISTINCT 'MW', NULL, NULL, NULL, c_statustype,
       ABS(TO_NUMBER(HASH('MW' || '|' || IFNULL(TO_VARCHAR(c_statustype), '') || '|')))
FROM {{ ref('int_transactions_mw__enriched') }}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Hash Key - Status Type"` | Generated | As above | NUMBER (PK) | Joins to the two fact keys |
| `"Brand Group"` | Constant | JCFA / MW | VARCHAR | Brand group |
| `"JCFA Status"` | C_STATUSTYPE (CDP_JC) | Passthrough | VARCHAR | Portfolio status |
| `"J.Crew Status"` | C_STATUSTYPEBRAND | When store LEVEL1CODE = JC | VARCHAR | J.Crew brand status |
| `"Factory Status"` | C_STATUSTYPEBRAND | When store LEVEL1CODE = FA | VARCHAR | Factory brand status |
| `"Madewell Status"` | C_STATUSTYPE (CDP) | Passthrough | VARCHAR | Madewell status |

---

#### Data Quality Checks

**Uniqueness:** `"Hash Key - Status Type"` unique.
**Referential Integrity:** JCFA `"Hash Key - Status Type"` and MW `"HASHKEY_StatusType MW"` resolve 100%.
**Accepted Values:** Status columns in (New, Continuing, Reactivated) or NULL.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - Status_Type MW',
        unique_key='"Hash Key - Status Type"',
        tags=['dimension', 'transaction', 'status_type', 'junk']
    )
}}
```

---

## Model Dependencies

```
int_transactions_jc__enriched, stg_cdp__jc_organization
int_transactions_mw__enriched
    ↓
dim_transaction_status_type_brand  ←  fact_transaction__jc, fact_transaction__mw
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_transaction_status_type_brand__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_transaction_status_type_brand__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_status_type_brand` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view.

---

## Special Considerations

### 1. Separate From `dim_transaction_status_type`
The existing dimension covers the FM/FQ/FY status grains. This one covers the brand split. They are kept apart so the legacy table stays unchanged (D06).

---

## Future Enhancements
1. **Merge status dimensions** into one model with grain and brand columns once BI is updated.
