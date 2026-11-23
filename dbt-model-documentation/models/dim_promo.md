# Promo Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_promo` model in DBT, replacing `USP_POPULATE_PROMO_DIMENSION` which appends new rows to `RPT."DIM PROMO"`. The dimension lists every promotion message ID applied to identified demand/shipped transaction items in either CDP, with a derived promo group and a persisted integer ID.

### Granularity

1 row per `MESSAGEID`.

### Purpose

- **Promo Identity:** Distinct promotion message IDs across MW and JCFA
- **Promo Grouping:** Groups variants of the same promo by prefix
- **Stable Key:** Integer `ID` used as `"Promo Id"` in `fact_transaction`

---

## Model Architecture

```
Staging Layer
int_transactions_mw__enriched, stg_cdp__mw_transaction_item_message_xref
int_transactions_jc__enriched, stg_cdp__jc_transaction_item_message_xref
(FY2023 archive tables dropped - D03)
dim_marketing_date (D02)
    ↓
dim_promo  (alias: RPT."DIM PROMO")  [incremental, append]
```

---

## Dimension Model

### dim_promo.sql

#### Purpose
Promotion lookup for transaction-level promo analysis.

#### Granularity
- **One row per MESSAGEID**
- Primary Key: `ID` (persisted integer); Natural Key: `MESSAGEID`

#### Source Tables & Join Logic

```sql
-- For each of 2 live transaction sources (MW, JC) - archives dropped (D03):
SELECT DISTINCT tim.messageid
FROM <transactionsummary> t
LEFT JOIN <transactionitemmessagexref> tim
    ON t.sourcetransactionitemnumber = tim.sourcetransactionitemnumber
LEFT JOIN <customersummary> cs ON t.mastercustomerid = cs.mastercustomerid
WHERE t.subtype IN ('Demand', 'Shipped')
  AND cs.buyeridentification = 'Identified'
  AND tim.messageid IS NOT NULL                                                       -- D16
  AND TO_DATE(t.transactiontimestamp) >= {{ fiscal_year_start_date(years_back=2) }}
```

New rows only:

```sql
{% if is_incremental() %}
WHERE messageid NOT IN (SELECT messageid FROM {{ this }})
{% endif %}
-- ID = COALESCE(MAX(ID),0) + RANK() OVER (ORDER BY messageid)
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `ID` | Generated | `MAX(ID) + RANK() OVER (ORDER BY MESSAGEID)` | NUMBER (PK) | Persisted promo key |
| `MESSAGEID` | TRANSACTIONITEMMESSAGEXREF.MESSAGEID | Distinct | VARCHAR | Promotion message ID |
| `"Promo Group"` | MESSAGEID | `CASE WHEN MESSAGEID LIKE '%-%' THEN SPLIT_PART(MESSAGEID,'-',1) || '-' ELSE MESSAGEID END` | VARCHAR | Prefix group |

---

#### Data Quality Checks

**Uniqueness:** `ID` unique; `MESSAGEID` unique.
**Completeness:** `ID` not null; exactly one row with NULL `MESSAGEID` (`ID = 0`, D16).
**Referential Integrity:** All non-null `fact_transaction."Promo Code"` values exist.

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        alias='DIM PROMO',
        unique_key='MESSAGEID',
        full_refresh=false,
        tags=['dimension', 'promo', 'shared']
    )
}}
```

---

## Model Dependencies

```
int_transactions_mw__enriched / stg_cdp__mw_transaction_item_message_xref
int_transactions_jc__enriched / stg_cdp__jc_transaction_item_message_xref
    ↓
dim_promo
    ↓
fact_transaction (JCFA + MW)
```

---

## Refresh Pipeline (D48)

**Shared persisted-key table** in `PROD_DATASTORE.MARKETING`, built by **both** brand pipelines (D49):

| Pipeline | Behavior |
|---|---|
| Madewell (`refresh_scope: mw`) | Scans only Madewell sources; `merge` on the natural key; new IDs from `seq_dim_promo` |
| Passport (`refresh_scope: jc`) | Scans only JCFA sources; same merge and sequence |

Existing rows keep their IDs. The sequence keeps new IDs unique even if both pipelines run at once, and the natural-key uniqueness test fails the job if two runs race on the same new key. IDs may have gaps.

---

## Special Considerations

### 1. Persisted IDs — Decision D05
Append-only key assignment. The first DBT run clones `RPT."DIM PROMO"`; never full-refresh.

### 2. Dedupe on MESSAGEID
`"Promo Group"` is deterministic from `MESSAGEID`, so new-row detection uses `MESSAGEID` alone.

### 3. FY2023 Archive Tables Dropped — Decision D03
FY2023 message IDs are already in the cloned table (D05), and the table is append-only, so the `DS_DEV` archive branches are removed. The model reads live CDP only.

### 4. Unknown Member — Decision D16 (Δ)
NULL `MESSAGEID` is excluded. A fixed row `ID = 0`, `MESSAGEID = NULL`, `"Promo Group" = 'No Promo'` is inserted once. Both transaction facts use `COALESCE(DP.ID, 0)`.

### 5. `BUYERIDENTIFICATION` Filter
`BUYERIDENTIFICATION` is a CUSTOMERSUMMARY column (also selected from it in the customer procedures). The join is kept, and the column is qualified as `cs.buyeridentification`.

---

## Future Enhancements
1. **Promo attributes:** Add promo description, type, discount value if a promo master exists.
2. **Seed-based grouping:** Replace prefix logic with a maintained mapping if groups need business names.
