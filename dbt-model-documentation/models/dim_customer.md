# Customer Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_customer` models in DBT, replacing the customer statements of two procedures that produce the same column layout:

| Procedure | Brand / CDP | Target | `"Source"` |
|---|---|---|---|
| `USP_POPULATE_ADHOC_CUSTOMER` (file `Adhoc Customer.sql`) | J.Crew + Factory / `CDP_JC` | `RPT."Adhoc Customer"` | `'JCFA'` |
| `USP_POPULATE_ADHOC_CUSTOMER_MW` (file `Adhoc_Customer_MW.sql`) | Madewell / `CDP` | `RPT."Adhoc_Customer_MW"` | `'MW'` |

The dimension contains master customer attributes: demographics, employee / suspect flags, loyalty status and sign-up, data-science segments, credit card holder status, email/SMS opt-in, and a key to store preference.

### Granularity

1 row per `MASTERCUSTOMERID` per CDP.

### Purpose

- **Customer Identity:** Master customer ID and integer `MASTERCUSTOMERKEY`
- **Demographics:** Gender, age, generation, household income, marital status (TransUnion)
- **Loyalty:** Tier, sign-up channel/date (bot-filtered), reward dollars
- **Marketability:** SFMC opt-in, emailable flags
- **Card Holders:** JCCC PLCC / Co-brand status (JCFA only)
- **Segments:** DS affinity, discount sensitivity, churn segments

---

## Model Architecture

```
Staging Layer
int_customers_{jc,mw}__enriched, stg_cdp__{jc,mw}_customer_all, {jcrew,madewell}_cdp_master_customer
dim_marketing_date (D02: enrollment fiscal weeks)
stg_salesforce__contact
stg_data_science__{jcfa,mw}_tu_demos                          (DS.PUBLIC.JCFA_TU_DEMOS / MW_TU_DEMOS)
stg_cdp__{jc,mw}_loyalty_customers / __delete / __merge
stg_cdp__{jc,fa,mw}_event_bounce, stg_cdp__{jc,fa,mw}_promo_sendjobs     (CDP_PROD.RAW.{JC,FA,MW}_BOUNCES / _SENDJOBS)
    ↓
Intermediate (shared with fact_transaction)
int_customer_demographics_{jc,mw}__deduplicated
int_sfmc_opt_ins_{jc,mw}__aggregated_to_customers
int_loyalty_enrollments_{jc,mw}__bot_flagged   (bot-filtered sign-ups)
int_customer_loyalty_signups_{jc,mw}__deduplicated
    ↓
dim_master_customer_key
    ↓
dim_customer__jc  (alias: RPT."Adhoc Customer")
dim_customer__mw    (alias: RPT."Adhoc_Customer_MW")
```

---

## Dimension Model

### dim_customer__jc.sql / dim_customer__mw.sql

#### Purpose
One customer dimension contract implemented per CDP. Columns that do not apply to a brand are NULL (e.g., JCCC columns for MW, `(MW)` segment columns for JCFA), so the two tables can be unioned.

#### Granularity
- **One row per MASTERCUSTOMERID**
- Primary Key: `MASTERCUSTOMERKEY` (from `dim_master_customer_key`)
- Natural Key: `MASTERCUSTOMERID`

#### Source Tables & Join Logic

```sql
FROM {{ ref('int_customers_jc__enriched') }} cs
JOIN {{ ref('dim_master_customer_key') }} ids
  ON cs.mastercustomerid = ids.mastercustomerid AND ids."Source" = 2     -- 1 for MW
LEFT JOIN {{ ref('int_customer_loyalty_signups_jc__deduplicated') }} ls ON cs.mastercustomerid = ls.mastercustomerid
LEFT JOIN {{ ref('int_sfmc_opt_ins_jc__aggregated_to_customers') }}   s  ON cs.mastercustomerid = s.mastercustomerid
LEFT JOIN {{ ref('int_customer_demographics_jc__deduplicated') }}  dg ON cs.mastercustomerid = dg.mastercustomerid
```

#### Fields Included

**Keys & Identifiers:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Source"` | Generated | `'JCFA'` / `'MW'` | VARCHAR | CDP / brand group |
| `MASTERCUSTOMERID` | CUSTOMERSUMMARY | Passthrough | VARCHAR | Natural key |
| `MASTERCUSTOMERKEY` | mastercustomer_ids."Customer Id" | Lookup | INT (PK) | Integer surrogate |
| `STORE_HASH_KEY` | CUSTOMERSUMMARY store columns | `MD5(...)` (see `dim_customer_store_preference`) | VARCHAR | FK to store preference |

**Demographics (TransUnion — `DS.PUBLIC.JCFA_TU_DEMOS` / `MW_TU_DEMOS`):**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"Gender"` | GENDER | M → Male, F → Female, else Missing | VARCHAR |
| `"Age"` | DOB (YYYYMM text) | Current year − birth year, −1 if birth month not reached | NUMBER |
| `"Birth Year"` | DOB | `LEFT(dob,4)::NUMBER` | NUMBER |
| `"Age Generations"` | Birth year | ≤1964 Boomers; 1965–80 Gen X; 1981–96 Millennials; 1997–2011 Gen Z; 2012+ Gen Alpha; else Missing | VARCHAR |
| `"HHI"` | "HHI" | Passthrough | NUMBER |
| `"HHI Buckets"` / `"HHI Buckets Sort"` | "HHI" | < $100K (1), $100K–$249K (2), $250K+ (3), Missing (4) | VARCHAR / NUMBER |
| `"Marital Status"` | MARITAL_STATUS | W/M/S/D → Widowed/Married/Single/Divorced, else Missing | VARCHAR |
| `"Gender Sort"`, `"Age Generation Sort"` | Derived | Display sort | NUMBER |
| `"Demographic Flag"` | Derived | Yes if a demographics row exists | VARCHAR |

**Customer Flags:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"Employee Flag"` | C_EMPLOYEEFLAG | 'Y' → Yes | VARCHAR |
| `"Current Employee"` | C_EMPLOYEEFLAG, C_EMPLOYEEENDDATE | Flag 'Y' and end date NULL → Included, else Excluded | VARCHAR |
| `"Suspect Flag"` / `"Suspect Flag Sort"` | C_SUSPECTFLAG | 'Y' → Yes (1), else No (2) | VARCHAR / NUMBER |
| `"Buyer Identification"` | BUYERIDENTIFICATION | Passthrough | VARCHAR |

**Loyalty:**

| Column | Source | Logic (JCFA / MW) | Type |
|---|---|---|---|
| `"Loyalty Flag"` | C_LOYALTYFLAG | 'Y' → Loyalty, else Non-Loyalty | VARCHAR |
| `"Loyalty Tier"` | C_LOYALTYTIER | JCFA: Green/Navy/Gold exact match. MW: LIKE insider/star/icon+/icon. Else Non-Loyalty | VARCHAR |
| `"Loyalty Sub Tier"` | C_LOYALTYTIER | Same, MW Icon+ → Icon | VARCHAR |
| `"Loyalty Signup Channel"` | int_customer_loyalty_signups__deduplicated | JCFA: online enrollment → Direct; retail loyalty customer → Retail. MW: online → Direct; `C_LOYALTYSIGNUPCHANNEL = 'POS'` → Retail | VARCHAR |
| `"Customer Loyalty Signup Date"` | C_LOYALTYSIGNUPDATE | `'YYYYMMDD'` text; **NULL when the sign-up was in a bot-enrollment week and flagged as bot** | VARCHAR |
| `"Reward Dollars Available"` | C_REWARDDOLLARSAVAILABLE | Passthrough | NUMBER |
| `"Customer Loyalty Last Redemption Date"` | C_LASTREDEMPTIONDATE | `TO_DATE()` | DATE |

**Data-Science Segments:** `"DS Department Affinity 1..3 (JC|FA|MW)"`, `"DS Discount Sensitivity Segment (JC|FA|MW)"`, `"DS Churn Segment (JC|FA|MW)"`, `"DS Class Affinity 1..3"` — passthrough from `C_DS*` columns (JCFA: `…JC` / `…FA` suffixed columns; MW: unsuffixed columns, class affinity MW only).

**JCCC Credit Card (JCFA only; NULL for MW):**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"Current PLCC CreditCardHolder"` | C_PLCCFLAG, C_PLCCCLOSEDATE | Flag 'Y' and close date NULL / 9999-01-01 / 1900-01-01 → Yes | VARCHAR |
| `"Current Cobrand CreditCardHolder"` | C_COBRANDFLAG, C_COBRANDCLOSEDATE | Flag 'Y' and close date NULL / 9999-01-01 → Yes | VARCHAR |
| `"Current JCCC CreditCardHolder"` | Derived | Either above → JCCC Cardholders | VARCHAR |
| `"Current JCCC Cardholder Type"` (+ Sort) | Derived | PLCC & Co-brand (3), PLCC (1), Co-brand (2), None (4) | VARCHAR |
| `"PLCC Flag"`, `"CoBrand Flag"` | C_PLCCFLAG, C_COBRANDFLAG | Passthrough | VARCHAR |
| `"PLCC Sign Up Date"`, `"PLCC Close Date"`, `"CoBrand Sign Up Date"`, `"CoBrand Close Date"` | C_* dates | `TO_DATE()` | DATE |

**Marketability:**

| Column | Source | Logic | Type |
|---|---|---|---|
| `"SFMC JC OPT in"`, `"SFMC FA OPT in"` (+ Sort) | SALESFORCE.SFC_CORE.CONTACT | `jc_optin_c` / `fa_optin_c` = TRUE with update date → Yes (1) | VARCHAR |
| `"SFMC MW OPT in"` (+ Sort) | CONTACT.MW_OPTIN_C | `= 'TRUE'` with update date → Yes (1) | VARCHAR |
| `JC_EMAILABLE`, `FA_EMAILABLE` (+ Sort) | DONOTEMAIL, EMAILSTATUS, C_DONOTEMAILJC/FA | Not do-not-email, status in (U,V), not brand do-not-email → Y | VARCHAR |
| `"Do Not Mail"` | DONOTMAIL | MW only | VARCHAR |
| `"Close Store"`, `"Distance to Closest Store"`, `"Primary Store"` | CLOSESTSTORE, CLOSESTSTOREDISTANCEGROUP, PRIMARYSTORE | MW only (JCFA NULL — in store preference) | VARCHAR |

---

#### Transformations

1. **Bot enrollment filter** (`int_loyalty_enrollments__bot_flagged`)
   - Active online loyalty enrollments since FY2024 up to last completed fiscal week, excluding deleted / merged-victim loyalty accounts, latest record per `external_customer_id`.
   - Enrollment is a *welcome bounce* if its email bounced a welcome-series send (hardcoded `emailname` lists per brand).
   - A brand-fiscal-week is a **bot week** when non-bounced enrollments / all enrollments < **0.8 (JCFA)** or **0.9 (MW)**.
   - Sign-up date is suppressed for bounced enrollments in bot weeks.
2. **SFMC opt-in** — aggregated per master customer via `mastercustomer.customerid = contact.id`.
3. **Age calculation** — based on `CURRENT_DATE`, so values change daily.

---

#### Data Quality Checks

**Uniqueness:** `MASTERCUSTOMERID` and `MASTERCUSTOMERKEY` unique per table, guaranteed by the dedupe in D23.
**Completeness:** Every CUSTOMERSUMMARY row present (inner join to key map must not drop rows).
**Accepted Values:** `"Loyalty Tier"`, `"Gender"`, `"Age Generations"`, `"HHI Buckets"`.
**Business Logic:** `"Age"` between 0 and 120 when not null.

---

## Configuration

```sql
{{
    config(
        materialized='table',
        alias='Adhoc Customer',          -- 'Adhoc_Customer_MW' for dim_customer__mw
        unique_key='MASTERCUSTOMERKEY',
        tags=['dimension', 'customer', 'jc']
    )
}}
```

Optional: `dim_customer` view = `UNION ALL` of both brand models.

---

## Model Dependencies

```
int_customers_{jc,mw}__enriched / customer / mastercustomer, dim_marketing_date
stg_salesforce__contact, stg_data_science__{jcfa,mw}_tu_demos
stg_cdp__{jc,mw}_loyalty_customers / __delete / __merge, stg_cdp__{jc,fa,mw}_event_bounce / sendjobs
    ↓
int_customer_demographics__deduplicated, int_sfmc_opt_ins__aggregated_to_customers,
int_loyalty_enrollments__bot_flagged, int_customer_loyalty_signups__deduplicated
    +  dim_master_customer_key
    ↓
dim_customer__jc, dim_customer__mw
```

---

## Refresh Pipeline (D48)

| Pipeline | Builds | Location |
|---|---|---|
| Madewell | `dim_customer__mw` (table) | `PROD_DATASTORE.MARKETING_MW` |
| J.Crew | `dim_customer__jc` (table) | `PROD_DATASTORE.MARKETING_JC` |
| Deploy (on code change) | `dim_customer` — public **view**: `UNION ALL` of both brand tables, with `brand_source` and `_dbt_loaded_at` | `PROD_DATASTORE.MARKETING` |

Each brand refreshes on its own schedule, and the view reflects it immediately. The legacy compatibility view maps to the brand table.

---

## Special Considerations

### 1. Shared Logic With Transaction Fact
Bot-enrollment, loyalty sign-up and welcome-bounce logic is built once as intermediate models, used by both this model and `fact_transaction` — see [shared logic](_shared_intermediate_logic.md).

### 2. One Row per Customer — Decision D23 (Δ)
- `int_customer_loyalty_signups__deduplicated`: `QUALIFY ROW_NUMBER() OVER (PARTITION BY mastercustomerid ORDER BY is_online_enrollment DESC, signup_date DESC) = 1`
- `int_customer_demographics__deduplicated`: `QUALIFY ROW_NUMBER() OVER (PARTITION BY mastercustomerid ORDER BY populated_attribute_count DESC, birth_year DESC) = 1`
Duplicate customer rows that the legacy `DISTINCT` let through are removed.

### 3. Unused MW Aggregation Dropped — Decision D24
`AGG_AND_BRAND` (portfolio / primary spend / omni flags) is not selected in the output, so it is removed. This also removes its mismatched join of MW transactions to `CDP_JC.PUBLIC.ORGANIZATIONSUMMARY`.

### 4. Bot Thresholds, Channel Labels, Email Lists — Decision D25
The current behavior is kept and parameterized: vars `bot_enrollment_threshold_jc: 0.8` and `bot_enrollment_threshold_mw: 0.9`. The MW channel labels are unchanged. Welcome-series email names move to `seed_welcome_series_emails` (brand, emailname), with the duplicate JCFA entries removed. The result is unchanged.

### 5. SFMC Opt-in Join
Kept as is: the legacy table already exposes this join and BI uses it. A `relationships` test (warn) from `stg_salesforce__contact.id` to CDP customer IDs monitors the match rate.

### 6. Demographics PII — Decision D26
Demographic columns get `meta: {pii: true}`, and a post-hook applies the existing Snowflake masking policy to those columns.

---

## Future Enhancements
1. **Single unioned dimension:** One `dim_customer` with `"Source"` once BI can switch.
2. **SCD Type 2:** Track tier / cardholder changes if historical customer state is needed (currently only current state).
3. **Proper date types:** `"Customer Loyalty Signup Date"` as DATE plus a separate date key.
