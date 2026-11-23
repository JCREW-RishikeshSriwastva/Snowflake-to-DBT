# Transaction Loyalty Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_transaction_loyalty` model in DBT, replacing `USP_POPULATE_TRANSACTION_LOYALTY_ADHOC` which rebuilds `RPT."Transaction - Loyalty Adhoc"`. The dimension describes the loyalty context **recorded on the transaction** (tier at purchase, points / offers / rewards redeemed) for both loyalty programs: Madewell Insider and J.Crew Passport.

### Granularity

1 row per distinct combination of the nine transaction loyalty columns, per brand, all history (D18).

### Purpose

- **Loyalty Tier at Purchase:** Insider / Star / Icon / Icon+ (MW), Green / Navy / Gold (JCFA)
- **Redemption Flags:** Points, offers, rewards redeemed
- **Codes:** Offer POS codes, reward codes

---

## Model Architecture

```
Staging Layer
int_transactions_mw__enriched
int_transactions_jc__enriched
    ↓
dim_transaction_loyalty  (alias: RPT."Transaction - Loyalty Adhoc")
```

---

## Dimension Model

### dim_transaction_loyalty.sql

#### Granularity
- Primary Key: `HASHKEY_LOYALTY` = `ABS(HASH(<9 loyalty columns>))`; MW variant appends `'MW'` instead of the final `'|'`, keeping MW and JCFA keys distinct.

#### Source Tables & Join Logic

```sql
SELECT DISTINCT ... FROM {{ ref('int_transactions_mw__enriched') }}
UNION
SELECT DISTINCT ... FROM {{ ref('int_transactions_jc__enriched') }} t
```

#### Fields Included

**Keys:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `HASHKEY_LOYALTY` | Generated | `ABS(HASH(C_LOYALTYFLAG|C_LOYALTYPOINTSREDEEMEDFLAG|C_LOYALTYTIER|C_OFFERSPOSCODES|C_OFFERSREDEEMED|C_OFFERSREDEEMEDFLAG|C_REWARDSCODES|C_REWARDSREDEEMED|C_REWARDSREDEEMEDFLAG` + `'MW'` or `'|'`)) | NUMBER (PK) | Joins to `fact_transaction."Hash Key - Loyalty"` |

**Loyalty Attributes:**

| Column | Source | Logic (MW / JCFA) | Type |
|---|---|---|---|
| `"Loyalty Flag (Yes/No)"` | C_LOYALTYFLAG | NOT NULL → Yes | VARCHAR |
| `"Loyalty Points Redeemed Flag (Yes/No)"` | C_LOYALTYPOINTSREDEEMEDFLAG | 'Y' → Yes | VARCHAR |
| `"Loyalty Tier"` | C_LOYALTYTIER | MW: LIKE INSIDER/STAR/ICON+/ICON → Insider/Star/Icon+/Icon; JCFA: GREEN/NAVY/GOLD; else Non-Loyalty | VARCHAR |
| `"Loyalty Sub Tier"` | C_LOYALTYTIER | As above but MW ICON+ → Icon | VARCHAR |
| `"Loyalty Tier Sort"` | Derived | MW Insider 1, Star 2, Icon 3, Icon+ 4; JCFA Green 6, Navy 7, Gold 8; Non-Loyalty 5 | NUMBER |
| `"Loyalty Sub Tier Sort"` | Derived | Same scheme on sub tier | NUMBER |
| `"Loyalty/Non-Loyalty"` | Derived | Any tier → Loyalty | VARCHAR |
| `"Transaction Loyalty Flag (Yes/No)"` | C_LOYALTYTIER | Exact match to program tiers (upper case) → Yes | VARCHAR |
| `"Offer Pos Codes"` | C_OFFERSPOSCODES | `LOWER(TRIM())` | VARCHAR |
| `"Offers Redeemed"` | C_OFFERSREDEEMED | Passthrough | VARCHAR |
| `"Offer Redeemed Flag (Yes/No)"` | C_OFFERSREDEEMEDFLAG | 'Y' → Yes | VARCHAR |
| `"Reward Codes"` | C_REWARDSCODES | Passthrough | VARCHAR |
| `"Rewards Redeemed"` | C_REWARDSREDEEMED | Passthrough | VARCHAR |
| `"Rewards Redeemed Flag (Yes/No)"` | C_REWARDSREDEEMEDFLAG | 'Y' → Yes | VARCHAR |
| `* Sort` columns | Derived | Yes → 1, No → 2 for offer, rewards and transaction-loyalty flags | NUMBER |

---

#### Transformations

1. **Tier normalization** — `UPPER(C_LOYALTYTIER) LIKE '%…%'` pattern matching; order matters (`ICON+` before `ICON`).
2. **Brand-specific hash suffix** — `'MW'` suffix for Madewell rows. The fact must use the identical expression (see `fact_transaction`).

---

#### Data Quality Checks

**Uniqueness:** `HASHKEY_LOYALTY` unique.
**Accepted Values:** `"Loyalty Tier"` in (Insider, Star, Icon, Icon+, Green, Navy, Gold, Non-Loyalty).
**Referential Integrity:** All fact loyalty hash keys resolve.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Transaction - Loyalty Adhoc',
        unique_key='HASHKEY_LOYALTY',
        tags=['dimension', 'transaction', 'loyalty', 'junk']
    )
}}
```

---

## Model Dependencies

```
int_transactions_mw__enriched
int_transactions_jc__enriched
    ↓
dim_transaction_loyalty
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_transaction_loyalty__mw` (table, MW sources only) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_transaction_loyalty__jc` (table, JCFA sources only) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_transaction_loyalty` — public **view**: `SELECT DISTINCT` over both brand tables (keys are value-based, so the same key from both brands collapses to one row) | `PROD_DATASTORE.MARKETING` |

The legacy compatibility view (one table for both brands) maps to the public view.

---

## Special Considerations

### 1. Tier Matching — Decision D19 (Δ)
`"Transaction Loyalty Flag (Yes/No)"` (and its sort) uses `UPPER(C_LOYALTYTIER) IN (…)`, consistent with the case-insensitive `"Loyalty Tier"`. Only mixed-case source values change.

### 2. Tier Mapping Seed — Decision D04
All tier → label → sort mappings come from `seed_loyalty_tier` (program, raw pattern, tier, sub tier, and one column per sort scheme, so existing numbers are kept) — see [shared logic](_shared_intermediate_logic.md).

### 3. No Date Filter — Decision D18
Built from all history.

---

## Future Enhancements
1. **Tier seed:** Centralize tier labels and sort orders.
2. **Split codes:** Offer / reward codes are comma lists; a bridge table would allow per-code analysis.
