# Transaction JCCC (Credit Card) Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_transaction_jccc` model in DBT, replacing `USP_POPULATE_TRANSACTION_JCCC_ADHOC` which rebuilds `RPT."Transaction - JCC Adhoc"`. The dimension describes whether a transaction was tendered on a J.Crew credit card (PLCC or Co-brand).

### Granularity

1 row per distinct (`C_COBRANDFLAG`, `C_PLCCFLAG`) on JCFA transactions (all history, D18), plus a static Madewell "None" row.

### Purpose

- **JCCC Tender Analysis:** Yes/No and card type (PLCC, Co-brand, both, none)

---

## Model Architecture

```
Staging Layer
int_transactions_jc__enriched
    ↓
dim_transaction_jccc  (alias: RPT."Transaction - JCC Adhoc")
```

---

## Dimension Model

### dim_transaction_jccc.sql

#### Granularity
- Primary Key: `"HASHKEY_JCC"` = `ABS(HASH(C_COBRANDFLAG|C_PLCCFLAG|))`

#### Source Tables & Join Logic

```sql
-- MW static row (MW has no JCCC columns)
SELECT ABS(TO_NUMBER(HASH('||'))) AS "HASHKEY_JCC", NULL, NULL, 'No', 'None'
UNION
SELECT DISTINCT ...
FROM {{ ref('int_transactions_jc__enriched') }} t
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"HASHKEY_JCC"` | Generated | `ABS(TO_NUMBER(HASH(IFNULL(C_COBRANDFLAG,'')||'|'||IFNULL(C_PLCCFLAG,'')||'|')))` | NUMBER (PK) | Joins to `fact_transaction."Hash Key - JCC"` |
| `"CoBrand Flag"` | C_COBRANDFLAG | Passthrough | VARCHAR | Co-brand card used |
| `"PLCC Code"` | C_PLCCFLAG | Passthrough | VARCHAR | PLCC card used |
| `"JCCC Flag"` | Derived | `'Yes'` if either flag = 'Y', else `'No'` | VARCHAR | Any JC credit card |
| `"JCCC Card Type"` | Derived | Both → `PLCC & Co-brand`; PLCC → `PLCC`; Co-brand → `Co-brand`; else `None` | VARCHAR | Card type |

---

#### Data Quality Checks

**Uniqueness:** `"HASHKEY_JCC"` unique.
**Accepted Values:** `"JCCC Card Type"` in (PLCC & Co-brand, PLCC, Co-brand, None).

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - JCC Adhoc',
        unique_key='"HASHKEY_JCC"',
        tags=['dimension', 'transaction', 'jccc', 'junk']
    )
}}
```

---

## Model Dependencies

```
int_transactions_jc__enriched
    ↓
dim_transaction_jccc
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| J.Crew | `dim_transaction_jccc__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_jccc` — public **view**: the JCFA table `UNION` the static Madewell 'None' row | `PROD_DATASTORE.MARKETING` |

The Madewell pipeline builds nothing for this dimension.

---

## Special Considerations

### 1. Flag Value Domain — Decision D07
Here flags are compared to `'Y'`. In `PASSPORT COUPON STATS AND USAGE` the same columns are compared to numbers (`C_PLCCFLAG IN (1,3)`, `C_COBRANDFLAG = 1`). Staging adds normalized booleans that accept **both** domains:
```sql
c_plccflag = 'Y' OR TRY_TO_NUMBER(c_plccflag) IN (1, 3) AS is_plcc_tender,
c_cobrandflag = 'Y' OR TRY_TO_NUMBER(c_cobrandflag) = 1  AS is_cobrand_tender
```
`"JCCC Flag"` and `"JCCC Card Type"` use these booleans; the raw columns stay in the hash (D06). Test **V2** (`accepted_values`, warn) shows the real domain.

### 2. Static Rows — Decision D18
The transaction scan is kept (all history, no FY filter) plus the static MW row. Identical rows collapse by `UNION`.

---

## Future Enhancements
1. **Seed-based dimension:** Replace transaction scan with a small seed of flag combinations.
