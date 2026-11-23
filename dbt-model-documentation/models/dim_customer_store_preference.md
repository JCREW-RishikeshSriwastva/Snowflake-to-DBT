# Customer Store Preference Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_customer_store_preference` models in DBT, replacing the second statement of the two customer procedures:

| Procedure | Target |
|---|---|
| `USP_POPULATE_ADHOC_CUSTOMER` | `RPT."Customer - Store Preference ADHOC"` (JCFA) |
| `USP_POPULATE_ADHOC_CUSTOMER_MW` | `RPT."Customer - Store Preference MW ADHOC"` (MW) |

It is a junk dimension of closest / primary / preferred store combinations, referenced from `dim_customer.STORE_HASH_KEY`.

### Granularity

1 row per distinct store-preference combination (not per customer).

### Purpose

- **Store Proximity:** Closest store and distance group (overall, J.Crew, Factory, Madewell)
- **Store Loyalty:** Primary store and preferred physical store of purchase
- **Primary Sales Channel**

---

## Model Architecture

```
int_customers_jc__enriched, stg_cdp__jc_organization
int_customers_mw__enriched, stg_cdp__mw_organization
    ↓
dim_customer_store_preference__jc  (alias: RPT."Customer - Store Preference ADHOC")
dim_customer_store_preference__mw    (alias: RPT."Customer - Store Preference MW ADHOC")
```

---

## Dimension Model

### dim_customer_store_preference__jc.sql / __mw.sql

#### Granularity
- Primary Key: `STORE_HASH_KEY`
  - JCFA: `MD5(CLOSESTSTORE|C_CLOSESTSTOREFA|C_CLOSESTSTOREJC|CLOSESTSTOREDISTANCEGROUP|C_DISTANCETOCLOSESTSTOREFA|C_DISTANCETOCLOSESTSTOREJC|PRIMARYSTORE|C_PRIMARYPHYSICALSTOREJC|C_PRIMARYPHYSICALSTOREFA|PRIMARYORGANIZATION)`
  - MW: `MD5('MW'|CLOSESTSTORE|CLOSESTSTOREDISTANCEGROUP|PRIMARYSTORE)`

#### Source Tables & Join Logic

```sql
-- JCFA
FROM {{ ref('int_customers_jc__enriched') }} a
LEFT JOIN {{ ref('stg_cdp__jc_organization') }} b ON a.c_primaryphysicalstorejc = b.id
LEFT JOIN {{ ref('stg_cdp__jc_organization') }} c ON a.c_primaryphysicalstorefa = c.id
-- MW
FROM {{ ref('int_customers_mw__enriched') }} a
LEFT JOIN {{ ref('stg_cdp__mw_organization') }} b ON a.primarystore = b.id
```

#### Fields Included

| Column | Source (JCFA) | Source (MW) | Logic | Type |
|---|---|---|---|---|
| `STORE_HASH_KEY` | store columns | store columns | MD5 (above) | VARCHAR (PK) |
| `"Close Store"` | CLOSESTSTORE | NULL | Passthrough | VARCHAR |
| `"Closest Store (Factory)"` / `"(JCrew)"` | C_CLOSESTSTOREFA / JC | NULL | Passthrough | VARCHAR |
| `"Distance to Closest Store"` | CLOSESTSTOREDISTANCEGROUP | NULL | Passthrough | VARCHAR |
| `"Distance to Closest Store (Factory)"` / `"(JCrew)"` | C_DISTANCETOCLOSESTSTOREFA / JC | NULL | Passthrough | VARCHAR |
| `"Primary Store"` | PRIMARYSTORE | NULL | Passthrough | VARCHAR |
| `"Preferred Store of Purchase (JCrew)"` / `"(Factory)"` | C_PRIMARYPHYSICALSTOREJC/FA + LEVEL3NAME | NULL | `CONCAT(id, ' - ', store name)` | VARCHAR |
| `"Primary Sales Channel"` | PRIMARYORGANIZATION | NULL | Passthrough | VARCHAR |
| `"Close Store MW"` | NULL | CLOSESTSTORE | Passthrough | VARCHAR |
| `"Distance to Closest Store MW"` | NULL | CLOSESTSTOREDISTANCEGROUP | Passthrough | VARCHAR |
| `"Primary Store MW"` | NULL | PRIMARYSTORE | Passthrough | VARCHAR |
| `"Preferred Store of Purchase (MW)"` | NULL | PRIMARYSTORE + LEVEL3NAME | `CONCAT()` | VARCHAR |

---

#### Data Quality Checks

**Uniqueness:** `STORE_HASH_KEY` unique (expected, since all hashed columns are output columns and the store name is functionally dependent on the store ID).
**Referential Integrity:** All `dim_customer.STORE_HASH_KEY` values exist (requires the hash macro to be identical in both models).

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Customer - Store Preference ADHOC',
        unique_key='STORE_HASH_KEY',
        tags=['dimension', 'customer', 'store', 'junk']
    )
}}
```

---

## Model Dependencies

```
int_customers_{jc,mw}__enriched, stg_cdp__{jc,mw}_organization
    ↓
dim_customer_store_preference__{jc,mw}   ←  dim_customer.STORE_HASH_KEY
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_customer_store_preference__mw` (table) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_customer_store_preference__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_customer_store_preference` — public **view**: `UNION ALL` of both brand tables, with `brand_source` and `_dbt_loaded_at` | `PROD_DATASTORE.MARKETING` |

Each brand refreshes on its own schedule, and the view reflects it immediately. The legacy compatibility view maps to the brand table.

---

## Special Considerations

### 1. CONCAT With NULL Store
`CONCAT(NULL, ' - ', NULL)` returns NULL in Snowflake, so customers without a preferred store get NULL — expected.

### 2. Hash Macro Reuse — Decision D06
`store_preference_hash_key(brand)` is implemented once and used by both `dim_customer` and this model, with the legacy expressions unchanged.

---

## Future Enhancements
1. **Organization FK:** Store `ORGANIZATIONID` from `dim_organization` instead of concatenated text.
