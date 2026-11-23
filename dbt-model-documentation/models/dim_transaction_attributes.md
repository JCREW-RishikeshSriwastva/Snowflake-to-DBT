# Transaction Attributes Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_transaction_attributes` model in DBT, replacing the first statement of `USP_POPULATE_TRANSACTION_ATTRIBUTES_ADHOC`, which rebuilds `RPT."Transaction - Attributes  Adhoc"` (note: two spaces in the name). It is a small "junk" dimension of transaction line descriptors.

### Granularity

1 row per distinct (`SUBTYPE`, `C_DIRECTRETURNSTORE`, `C_DEVICETYPE`) across both CDPs, all history (D18).

### Purpose

- **Line Sub Type:** Demand / Shipped / Return etc.
- **Device Type:** App, Call Center, Mobile Web, Single Swipe, Desktop Web
- **Direct Return Store** flag

---

## Model Architecture

```
Staging Layer
int_transactions_mw__enriched
int_transactions_jc__enriched
    ↓
dim_transaction_attributes  (alias: RPT."Transaction - Attributes  Adhoc")
```

---

## Dimension Model

### dim_transaction_attributes.sql

#### Granularity
- Primary Key: `"HASHKEY_Transaction_Attributes"` = `ABS(HASH(SUBTYPE|C_DIRECTRETURNSTORE|C_DEVICETYPE|))`

#### Source Tables & Join Logic

```sql
SELECT DISTINCT ... FROM {{ ref('int_transactions_mw__enriched') }}
UNION
SELECT DISTINCT ... FROM {{ ref('int_transactions_jc__enriched') }} t
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"HASHKEY_Transaction_Attributes"` | Generated | `ABS(TO_NUMBER(HASH(IFNULL(SUBTYPE,'')||'|'||IFNULL(C_DIRECTRETURNSTORE,'')||'|'||IFNULL(C_DEVICETYPE,'')||'|')))` | NUMBER (PK) | Joins to `fact_transaction."Hash Key - Transaction Attributes"` |
| `"Transaction Line Sub Type"` | SUBTYPE | Passthrough | VARCHAR | Line sub type |
| `"Direct Return Store"` | C_DIRECTRETURNSTORE | Passthrough | VARCHAR | Direct return store |
| `"Device Type"` | C_DEVICETYPE | APP → App; CALL → Call Center; MBL → Mobile Web; RTL/SWP → Single Swipe; WEB → Desktop Web; else NULL | VARCHAR | Device / channel of sale |

---

#### Data Quality Checks

**Uniqueness:** Hash key unique. Note: two raw device codes (RTL, SWP) map to the same label but produce different hash keys — expected.
**Referential Integrity:** All fact hash keys exist.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - Attributes  Adhoc',
        unique_key='"HASHKEY_Transaction_Attributes"',
        tags=['dimension', 'transaction', 'junk']
    )
}}
```

---

## Model Dependencies

```
int_transactions_mw__enriched
int_transactions_jc__enriched
    ↓
dim_transaction_attributes
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_transaction_attributes__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_transaction_attributes__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_attributes` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view.

---

## Special Considerations

### 1. No Date Filter — Decision D18
The legacy year filters (MW calendar `YEAR >= 2021`, JCFA `FISCALYEAR >= 2021`) are removed. The dimension is built from all history, so every fact key resolves. The TIMESUMMARY join is no longer needed.

### 2. Shared Hash Macro
All junk-dimension keys use `ABS(TO_NUMBER(HASH(IFNULL(TO_VARCHAR(col),'') || '|' ...)))`. Implement as macro `hash_key([cols])` used by both dimension and fact.

---

## Future Enhancements
1. **Device mapping seed:** Move device code labels into a seed.
