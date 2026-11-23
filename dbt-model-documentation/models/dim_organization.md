# Organization Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_organization` model in DBT, replacing `USP_POPULATE_ORGANIZATION_ADHOC` which rebuilds `RPT."Organization ADHOC"`. The dimension contains all stores and digital channels for J.Crew, Factory and Madewell, enriched with store hierarchy and comp-store attributes from the EDW location master.

### Granularity

1 row per organization (store / digital channel) ID per CDP instance.

### Purpose

- **Store Identity:** Store name, ID-name label, location
- **Brand & Channel:** Brand name/sort, Retail vs Direct, Stores vs Ecomm
- **Store Hierarchy:** Region, Sub Region, District from EDW `Location`
- **Comp Status:** Comp / NSO / Closed / Upcoming classification

---

## Model Architecture

```
Staging Layer
stg_cdp__jc_organization   (CDP_JC.PUBLIC.ORGANIZATIONSUMMARY)
stg_cdp__mw_organization   (CDP.PUBLIC.ORGANIZATIONSUMMARY)
dim_location                 (EDWPRD.RPT."Location")
    ↓
dim_organization  (alias: RPT."Organization ADHOC")
```

---

## Dimension Model

### dim_organization.sql

#### Purpose
Store / channel master for marketing reporting. Joined to transactions via `"Organization ID"`.

#### Granularity
- **One row per organization ID** (JCFA and MW unioned with `UNION ALL`)
- Natural Key: `"Id"` (ORGANIZATIONSUMMARY.ID)
- Surrogate Key: `ORGANIZATIONID` (persisted integer)

#### Source Tables & Join Logic

```sql
-- org_summary = JCFA UNION ALL MW organization summary
FROM org_summary AS t
LEFT JOIN location AS l                          -- dim_location, distinct, excl. LBDI/LBDF/LBDM
    ON t.org_id = l."Store Number"
   AND t."Brand Name" = l."Brand"
{% if is_incremental() or existing_keys %}
LEFT JOIN {{ this }} AS prev ON prev."Id" = t.org_id AND prev."Brand Name" = t."Brand Name"   -- preserve ORGANIZATIONID (D10)
{% endif %}
```

#### Fields Included

**Keys & Identifiers:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Id"` | ORGANIZATIONSUMMARY.ID | Passthrough | VARCHAR(10) | Store / org natural ID |
| `ORGANIZATIONID` | Generated | Previous value for `"Id"`; new IDs = `MAX(ORGANIZATIONID) + ROW_NUMBER() OVER (ORDER BY "Id")` | NUMBER(10,0) | Persisted surrogate key |

**Store Attributes:**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Brand Name"` | O.LEVEL1NAME | JCFA: `'JCrew'` → `'J.Crew'`; MW passthrough | VARCHAR | Brand |
| `"Store Name"` | O.LEVEL3NAME | Passthrough | VARCHAR | Store name |
| `"Store Id Name"` | O.ID, O.LEVEL3NAME | `CONCAT(ID, ' - ', LEVEL3NAME)` | VARCHAR | Display label |
| `"Country"`, `"State"`, `"City"` | O.COUNTRY / STATE / CITY | Passthrough | VARCHAR | Location |
| `"Store Open Date"` | O.C_STOREOPENDATE | `::DATE` | DATE | CDP open date |
| `"Store Open Year"` | O.C_STOREOPENDATE | `YEAR()` | NUMBER | Open year |
| `STATUS` | O.STATUS | Passthrough | VARCHAR | e.g. OPEN / CLOSED |
| `"Store Type"` | O.TYPE | Physical → Retail, Digital → Direct | VARCHAR | Distribution channel |
| `"Type"` | O.TYPE | Digital → `'Ecomm'`, else `'Stores'` | VARCHAR | Channel group |
| `"Actual Store Type"` | O.TYPE | Same as `"Type"` | VARCHAR | Duplicate of `"Type"` |

**Brand Attributes:**

| Column | Logic | Type | Description |
|---|---|---|---|
| `"Brand"` | `= "Brand Name"` | VARCHAR | Duplicate of Brand Name |
| `"Brand Sort"` / `"Brand ID"` | J.Crew 1, Factory 2, Madewell 3 | NUMBER | Sort / ID |
| `"Brand M&P Id"` | J.Crew 2, Factory 2, Madewell 1 | NUMBER | M&P grouping |

**Store Hierarchy (EDW Location):**

| Column | Source | Logic | Type | Description |
|---|---|---|---|---|
| `"Region"`, `"Sub Region"`, `"District"` | Location | Passthrough | VARCHAR | Store hierarchy |
| `"Store Opened Date"`, `"Store Closed Date"` | Location | Passthrough | DATE | EDW open/close dates |
| `"Store Opened FY"` | Location."Store Opened Year" | Passthrough | NUMBER | Opening fiscal year |
| `"Store Concept"` | Location."Store Concept" | `'VALUE CENTER'` → Value Center, `'OUTLET'` → Outlet, else `''` | VARCHAR | Store concept |
| `"Store Concept ID"` | Derived | Value Center 1, Outlet 2, else 3 | INT | Sort |
| `"Store Comp Indicator"` | Location / O.STATUS | NULL and STATUS = 'CLOSED' → `'X'`, else Location value | VARCHAR | C / N / X / O |
| `"Store Comp Key"` | Derived | C 1, N 2, X 3, O 4, else 0 | INT | Sort |
| `"Store Comp Value"` | Derived | C Comp Store, N NSO's, X Closed Store, O Upcoming Store | VARCHAR | Label |
| `"Channel Id"` | Derived | Stores 1, Ecomm 2, else 3 — from derived channel group (D09) | INT | Channel sort |
| `"Last Modified Date"` | Generated | `CURRENT_TIMESTAMP` (proposed; currently left NULL) | TIMESTAMP | Audit |

---

#### Transformations

1. **Brand normalization** — `CASE WHEN LEVEL1NAME = 'JCrew' THEN 'J.Crew' ELSE LEVEL1NAME END` (JCFA only).
2. **Closed-store comp override** — missing comp indicator on a CLOSED store becomes `'X'`.
3. **Persisted surrogate key** — previous `ORGANIZATIONID` reused; new stores get the next integers.

---

#### Data Quality Checks

**Uniqueness:** `ORGANIZATIONID` unique; (`"Id"`, `"Brand Name"`) unique (D10).
**Completeness:** `"Id"`, `"Brand Name"`, `ORGANIZATIONID` not null.
**Accepted Values:** `"Brand Name"` in (J.Crew, Factory, Madewell); `"Store Comp Indicator"` in (C, N, X, O) or null.
**Referential Integrity:** Every `organizationid` in transaction facts exists in this model.

---

## Configuration

```sql
{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key=['"Id"', '"Brand Name"'],     -- D10
        alias='Organization ADHOC',
        full_refresh=false,
        tags=['dimension', 'organization', 'shared']
    )
}}
```

Merge keeps `ORGANIZATIONID` for existing stores and refreshes all attributes.

---

## Model Dependencies

```
stg_cdp__jc_organization
stg_cdp__mw_organization
dim_location
    ↓
dim_organization
```

---

## Refresh Pipeline (D48)

**Shared persisted-key table** in `PROD_DATASTORE.MARKETING`, built by **both** brand pipelines (D49):

| Pipeline | Behavior |
|---|---|
| Madewell (`refresh_scope: mw`) | Scans only Madewell sources; `merge` on the natural key; new IDs from `seq_dim_organization` |
| Passport (`refresh_scope: jc`) | Scans only JCFA sources; same merge and sequence |

Existing rows keep their IDs. The sequence keeps new IDs unique even if both pipelines run at once, and the natural-key uniqueness test fails the job if two runs race on the same new key. IDs may have gaps.

---

## Special Considerations

### 1. Column Name Resolution — Decision D09 (Δ)
`"Store Comp Key"`, `"Store Comp Value"` and `"Channel Id"` reference names that exist both as source columns and output aliases. Snowflake resolves to the **source** column first. As a result, the legacy `"Channel Id"` is always 3, and the comp key/value ignore the closed-store `'X'` override.

**Decision:** Compute them in a CTE from the derived values:
```sql
derived AS (
  SELECT *,
         IFF(store_comp_indicator_raw IS NULL AND status = 'CLOSED', 'X', store_comp_indicator_raw) AS comp_ind,
         IFF(org_type = 'Digital', 'Ecomm', 'Stores') AS channel_group
  FROM joined
)
-- "Channel Id" = CASE channel_group WHEN 'Stores' THEN 1 WHEN 'Ecomm' THEN 2 ELSE 3 END
-- "Store Comp Key"/"Store Comp Value" from comp_ind
```
**Impact:** `"Channel Id"` becomes 1/2. Closed stores without an EDW indicator get comp key 3 / "Closed Store".

### 2. Cross-CDP ID Collisions — Decision D10
Natural key = (`"Id"`, `"Brand Name"`); `ORGANIZATIONID` is preserved on that pair. Test **V8**.

### 3. `RPT."ORGANIZATION SUMMARY"` — Decision D11
Treated as a legacy table. The coupon facts `ref('dim_organization')` and output the store `"Id"`. Test **V6** checks coverage.

### 4. Excluded Stores — Decision D12
Kept, as var `excluded_location_store_numbers: ['LBDI','LBDF','LBDM']`.

### 5. Persisted Keys — Decision D05
First DBT run is cloned from the legacy table; `full_refresh=false`.

---

## Future Enhancements
1. **Remove duplicate columns:** `"Brand"`/`"Brand Name"`, `"Type"`/`"Actual Store Type"`, `"Brand Sort"`/`"Brand ID"` once BI is updated.
2. **SCD Type 2:** Track store status / comp changes over time if historical comp analysis is needed.
3. **Seeds for mappings:** Move brand/comp/concept code-to-label mappings into seeds.
