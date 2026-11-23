# Transaction Status Type Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_transaction_status_type` model in DBT, replacing `USP_POPULATE_TRANSACTION_STATUS_TYPE_FINAL_ADHOC` which rebuilds `RPT."Transaction - Status Type"`. The dimension describes the customer status at the time of a transaction (New / Continuing / Reactivated) evaluated over the transaction, fiscal month, quarter and year.

### Granularity

1 row per distinct (status, status FM, status FQ, status FY) combination across both CDPs, all history (D18).

### Purpose

- **Customer Lifecycle:** New vs Continuing vs Reactivated buyer analysis at different time grains

---

## Model Architecture

```
Staging Layer
int_transactions_mw__enriched   (C_STATUSTYPE*)
int_transactions_jc__enriched   (C_STATUSTYPEBRAND*)
    ↓
dim_transaction_status_type  (alias: RPT."Transaction - Status Type")
```

---

## Dimension Model

### dim_transaction_status_type.sql

#### Granularity
- Primary Key: `"HASHKEY_StatusType"` = `ABS(HASH(status|FM|FQ|FY|))` — value-based, so the same combination from either CDP shares one key.

#### Source Tables & Join Logic

```sql
SELECT DISTINCT c_statustype, c_statustypefm, c_statustypefq, c_statustypefy, <hash>
FROM {{ ref('int_transactions_mw__enriched') }}
UNION
SELECT DISTINCT c_statustypebrand, c_statustypebrandfm, c_statustypebrandfq, c_statustypebrandfy, <hash>
FROM {{ ref('int_transactions_jc__enriched') }}
```

#### Fields Included

| Column | Source (MW / JCFA) | Logic | Type | Description |
|---|---|---|---|---|
| `"HASHKEY_StatusType"` | Generated | `ABS(TO_NUMBER(HASH(IFNULL(s,'')||'|'||IFNULL(fm,'')||'|'||IFNULL(fq,'')||'|'||IFNULL(fy,'')||'|')))` | NUMBER (PK) | Status combination key |
| `"Status Type"` | C_STATUSTYPE / C_STATUSTYPEBRAND | Passthrough | VARCHAR | Status at transaction |
| `"Status Type - Fiscal Month"` | C_STATUSTYPEFM / C_STATUSTYPEBRANDFM | Passthrough | VARCHAR | Status within fiscal month |
| `"Status Type - Fiscal Quarter"` | C_STATUSTYPEFQ / C_STATUSTYPEBRANDFQ | Passthrough | VARCHAR | Status within fiscal quarter |
| `"Status Type - Fiscal Year"` | C_STATUSTYPEFY / C_STATUSTYPEBRANDFY | Passthrough | VARCHAR | Status within fiscal year |

---

#### Data Quality Checks

**Uniqueness:** `"HASHKEY_StatusType"` unique.
**Accepted Values:** Status columns in (New, Continuing, Reactivated) or NULL.
**Referential Integrity:** `fact_transaction` status hash keys resolve (see consideration 1).

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - Status Type',
        unique_key='"HASHKEY_StatusType"',
        tags=['dimension', 'transaction', 'status_type', 'junk']
    )
}}
```

---

## Model Dependencies

```
int_transactions_mw__enriched
int_transactions_jc__enriched
    ↓
dim_transaction_status_type
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_transaction_status_type__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_transaction_status_type__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_status_type` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view.

---

## Special Considerations

### 1. Fact Status Keys and Their Dimensions — Decision D20
The transaction facts produce several status keys:

| Fact column | Built from | Dimension? |
|---|---|---|
| `"Hash Key - Status Type Brand"` (JCFA) | C_STATUSTYPEBRAND* | This model |
| `"Hash Key - Status Type All"` (JCFA) | JCFA C_STATUSTYPE* | Matches by value only |
| `"Hash Key - Status Type"` (MW) | C_STATUSTYPE* | This model |
| `"Hash Key - Status Type"` (JCFA) | jcfa_status / jc_status / fa_status | [dim_transaction_status_type_brand](dim_transaction_status_type_brand.md) (D20) |
| `"HASHKEY_StatusType MW"` (MW) | `'MW' | C_STATUSTYPE` | [dim_transaction_status_type_brand](dim_transaction_status_type_brand.md) (D20) |

### 2. Brand vs Portfolio Status — Decision
Kept as in the legacy table. JCFA rows use brand-level status (`C_STATUSTYPEBRAND*`), and MW is a single brand, so `C_STATUSTYPE*` is its brand status. The two are equivalent in meaning. JCFA portfolio status is exposed through `"Hash Key - Status Type All"`.

### 3. No Date Filter — Decision D18
Built from all history.

---

## Future Enhancements
1. **Seed-based dimension:** All combinations of {New, Continuing, Reactivated, NULL}⁴ fit in a small seed.
2. **Consolidate status keys:** One status dimension per grain instead of multiple hash variants.
