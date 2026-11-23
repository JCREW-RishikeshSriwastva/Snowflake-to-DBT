# Transaction Payment Method Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_transaction_payment_method` model in DBT, replacing the second statement of `USP_POPULATE_TRANSACTION_ATTRIBUTES_ADHOC`, which rebuilds `rpt."Transaction - Payment Method"`. It is a bridge-style dimension: each transaction's *combination* of payment methods is hashed, and the dimension lists every individual method inside each combination.

### Granularity

1 row per (`paymentmethodid`, `payment_methods` combination).

### Purpose

- **Split Tender Analysis:** Filter transactions by any payment method in their tender mix
- **Payment Attributes:** Payment method description and type

---

## Model Architecture

```
Staging Layer
stg_cdp__jc_transaction_payment_method_xref, stg_cdp__payment_method
stg_cdp__mw_transaction_payment_method_xref, stg_cdp__payment_method
    ↓
int_transaction_payments__aggregated_to_transactions   (shared with fact_transaction)
    ↓
dim_transaction_payment_method  (alias: rpt."Transaction - Payment Method")
```

---

## Dimension Model

### dim_transaction_payment_method.sql

#### Granularity
- Composite key: (`paymentmethodid`, `payments_hash_key`)
- `payments_hash_key` is **not unique** (one row per method within a combination) — fact-to-dimension relationship is many-to-many.

#### Source Tables & Join Logic

```sql
-- int_transaction_payments__aggregated_to_transactions (per brand)
SELECT transactionid,
       LISTAGG(DISTINCT paymentmethodid, ',') WITHIN GROUP (ORDER BY paymentmethodid) AS payment_methods
FROM {{ ref('stg_cdp__jc_transaction_payment_method_xref') }}
WHERE DATE(transactiontimestamp) >= '2024-01-01'
GROUP BY transactionid

-- dimension
SELECT DISTINCT t.paymentmethodid, p.payment_methods,
       ABS(TO_NUMBER(HASH(IFNULL(p.payment_methods,'')))) AS payments_hash_key,
       pm.description, pm.type
FROM xref t
JOIN int_transaction_payments__aggregated_to_transactions p ON t.transactionid = p.transactionid
LEFT JOIN {{ ref('stg_cdp__payment_method') }} pm ON t.paymentmethodid = pm.id
-- UNION MW, UNION unknown row (all NULL, hash of '')
QUALIFY ROW_NUMBER() OVER (PARTITION BY paymentmethodid, payment_methods, payments_hash_key
                           ORDER BY description, type) = 1
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `paymentmethodid` | XREF.PAYMENTMETHODID | Passthrough | VARCHAR | Individual payment method |
| `payment_methods` | XREF | `LISTAGG(DISTINCT paymentmethodid, ',')` per transaction | VARCHAR | Sorted tender combination |
| `payments_hash_key` | Generated | `ABS(HASH(IFNULL(payment_methods,'')))` | NUMBER | Joins to `fact_transaction."Hash Key - Payment"` |
| `description` | PAYMENTMETHOD.DESCRIPTION | Passthrough | VARCHAR | Method description |
| `type` | PAYMENTMETHOD.TYPE | Passthrough | VARCHAR | Method type |

---

#### Data Quality Checks

**Uniqueness:** (`paymentmethodid`, `payments_hash_key`) unique.
**Referential Integrity:** Every `fact_transaction."Hash Key - Payment"` exists in `payments_hash_key`.
**Consistency:** The fact must compute `"Hash Key - Payment"` with the identical LISTAGG + HASH expression — reuse `int_transaction_payments__aggregated_to_transactions`.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - Payment Method',
        tags=['dimension', 'transaction', 'payment', 'bridge']
    )
}}
```

---

## Model Dependencies

```
stg_cdp__*_transaction_payment_method_xref, stg_cdp__payment_method
    ↓
int_transaction_payments__aggregated_to_transactions
    ↓
dim_transaction_payment_method        fact_transaction
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_transaction_payment_method__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_transaction_payment_method__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_payment_method` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view.

---

## Special Considerations

### 1. Cross-brand Payment Method IDs — Decision D22
The current dedupe is kept. Test **V3** (warn) flags any `paymentmethodid` with different descriptions across CDPs. If it fires, add `brand` to the key.

### 2. Start Date — Decision D04
Var `payment_method_start_date: '2024-01-01'`. Transactions before it get the unknown key, as today. The fact and this model read the same var.

### 3. Incremental Option
The LISTAGG per transaction scans the full xref; once volumes grow, `int_transaction_payments__aggregated_to_transactions` can be incremental on `transactiontimestamp`.

---

## Future Enhancements
1. **Proper bridge table:** Model as `bridge_transaction_payment_method` (transactionid, paymentmethodid) for clearer semantics.
