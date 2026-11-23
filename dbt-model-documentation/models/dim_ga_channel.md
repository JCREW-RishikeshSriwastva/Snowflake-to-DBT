# Marketing Channel Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_ga_channel` model in DBT, replacing `USP_POPULATE_GA_CHANNEL` which appends new rows to `RPT."GA CHANNEL"`. The dimension classifies last-touch attribution values (source, last-touch channel, initiative, campaign) into the marketing channel hierarchy used in reporting.

### Granularity

1 row per distinct combination of `"Source"`, `"Channel"`, `"Channel Type"`, `"Channel Sub Type"`, `"Initiative"`, `"Source Initiative"`, `C_CAMPAIGN`.

### Purpose

- **Channel Classification:** EMAIL, SMS, PAID SEARCH, SOCIAL, DISPLAY, AFFILIATE, REFERRAL, SEO, DIRECT, APP, etc.
- **Paid vs Free:** `"Channel Type"` split
- **Initiative Detail:** Transactional / Trigger / Branding / Promo emails, Brand vs Non-Brand search, social initiative, etc.
- **Stable Key:** Integer `ID` used as `"Channel Key"` in `fact_transaction`

---

## Model Architecture

```
Staging Layer
int_transactions_mw__enriched   (FY2023 archive dropped - D03)
int_transactions_jc__enriched
dim_marketing_date (D02)
    ↓
macro: classify_marketing_channel()   (shared with fact_transaction)
    ↓
dim_ga_channel  (alias: RPT."GA CHANNEL")  [incremental, append]
```

---

## Dimension Model

### dim_ga_channel.sql

#### Purpose
Marketing channel lookup. `fact_transaction` applies the same classification and joins on all seven attributes to retrieve `ID`.

#### Granularity
- One row per channel attribute combination
- Primary Key: `ID` (persisted integer)

#### Source Tables & Join Logic

```sql
-- all_channel: DISTINCT C_DEVICETYPE, C_LASTTOUCHCHANNEL, C_SOURCE, C_INITIATIVE, C_CAMPAIGN, TS.ID
-- from 4 transaction sources (same filters as dim_promo):
--   subtype IN ('Demand','Shipped') AND buyeridentification = 'Identified'
--   transaction date >= start of FY-2 (archives dropped, D03)
SELECT DISTINCT {{ classify_marketing_channel() }}
FROM all_channel
{% if is_incremental() %}
EXCEPT SELECT <7 attributes> FROM {{ this }}
{% endif %}
```

#### Fields Included

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `ID` | Generated | `MAX(ID) + RANK() OVER (ORDER BY 7 attributes)` | NUMBER (PK) | Persisted channel key |
| `"Source"` | C_SOURCE | `COALESCE(C_SOURCE, '')` | VARCHAR | Traffic source |
| `"Channel"` | C_LASTTOUCHCHANNEL, C_SOURCE, C_CAMPAIGN, C_INITIATIVE, C_DEVICETYPE, date ID | Large ordered CASE (rules differ before / after `20230528`) | VARCHAR | Marketing channel |
| `"Channel Type"` | Derived | AFFILIATE, PAID SEARCH, SOCIAL, DISPLAY → `PAID`; else `FREE` | VARCHAR | Paid vs free |
| `"Channel Type Sort"` | Derived | PAID 1, FREE 2 | NUMBER | Sort |
| `"Channel Sub Type"` | Derived | EMAIL/SMS → `EMAIL + SMS`; DIRECT/REFERRAL/ORGANIC SEARCH/SEO → `ORGANIC CHANNELS`; CUSTOMER SERVICE / OC NOT CAPTURED → `OTHER`; else `"Channel"` | VARCHAR | Channel group |
| `"Initiative"` | C_CAMPAIGN, C_INITIATIVE, C_SOURCE | CASE by channel: email campaign lists → Transactional / Trigger / Branding / Promo; paid search → Brand / Non-Brand / Shopping Ads; social → Dynamic / Promo / Product / Advantage Plus / Organic / Creator; referral → Forgot Password / Vendor / Alt Payment Methods / Shipping & Returns; else Other | VARCHAR | Initiative |
| `"Source Initiative"` | C_INITIATIVE | `COALESCE(C_INITIATIVE, '')` | VARCHAR | Raw initiative |
| `C_CAMPAIGN` | C_CAMPAIGN | `COALESCE(C_CAMPAIGN, '')` | VARCHAR | Raw campaign |

---

#### Transformations

1. **Channel classification macro** — The `"Channel"` / `"Channel Type"` / `"Channel Sub Type"` / `"Initiative"` CASE logic (~300 lines, with hardcoded campaign lists) is duplicated in this procedure, `Adhoc_Transaction` and `Adhoc_Transaction_MW`. Implement once as macro `classify_marketing_channel(date_id_col)` so dimension and fact can never drift.
2. **Date cutover** — rules change at date ID `20230528`.

---

#### Data Quality Checks

**Uniqueness:** `ID` unique; 7-column combination unique.
**Accepted Values:** `"Channel Type"` in (PAID, FREE); `"Channel"` in the defined list.
**Referential Integrity:** Monitor share of `fact_transaction` rows with `"Channel Key" = 0` (unmatched).

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        alias='GA CHANNEL',
        full_refresh=false,
        tags=['dimension', 'marketing_channel', 'shared']
    )
}}
```

---

## Model Dependencies

```
int_transactions_mw__enriched / int_transactions_jc__enriched
dim_marketing_date
    ↓
dim_ga_channel
    ↓
fact_transaction (JCFA + MW)
```

---

## Refresh Pipeline (D48)

**Shared persisted-key table** in `PROD_DATASTORE.MARKETING`, built by **both** brand pipelines (D49):

| Pipeline | Behavior |
|---|---|
| Madewell (`refresh_scope: mw`) | Scans only Madewell sources; `merge` on the natural key; new IDs from `seq_dim_ga_channel` |
| Passport (`refresh_scope: jc`) | Scans only JCFA sources; same merge and sequence |

Existing rows keep their IDs. The sequence keeps new IDs unique even if both pipelines run at once, and the natural-key uniqueness test fails the job if two runs race on the same new key. IDs may have gaps.

---

## Special Considerations

### 1. Hardcoded Campaign Lists
**Decision D04 / D17:** Campaign → initiative lists move to seed `seed_email_campaign_initiative` (campaign, initiative), owned by marketing. The macro joins the seed instead of using literal IN-lists.

### 2. Persisted IDs
**Decision D05 / D17:** Append-only. The first run clones `RPT."GA CHANNEL"`. When classification rules change, new rows are appended and existing IDs never change. Facts are rebuilt with the same macro, so every transaction (including history) points at the row for the **current** rules. Old rows stay for BI bookmarks.

### 3. Name "GA"
Despite the name, the source is CDP transaction last-touch attributes, not GA4 sessions.

---

## Future Enhancements
1. **Seed-driven source lists:** Extend seeds to the social / referral source lists.
2. **Rule versioning:** Add `classification_version` if rules change over time.
