# Vendor Dimension - DBT Model Design

## Overview

This document outlines the approach to building the `dim_vendor` table in DBT, which contains all vendor master data from SAP. The dimension provides a single source of truth for vendor attributes including identification, contact information, address details and status flags.

### Granularity

1 row per Vendor ID (LIFNR)

### Purpose

The vendor dimension serves as the primary reference for all vendor-related attributes:
- **Vendor Identity:** Unique identification and classification of vendors
- **Contact Information:** Address and phone details for vendor communication
- **Status Tracking:** Active/blocked/deleted status flags for vendor management
- **Analytics Foundation:** Enables vendor-centric analysis and reporting

---

## Model Architecture

```
Staging Layer
stg_sap__lfa1 (Vendor Master)
stg_sap__adrc (Address Master)
    ↓
dim_vendor (Final Dimension)
```

---

## Dimension Model

### dim_vendor.sql

#### Purpose
Create the vendor dimension table with all vendor master attributes including identification, classification, primary address, primary contact details and status flags. This is the single source of truth for vendor information across all analytics use cases.

#### Granularity
- **One row per Vendor ID (LIFNR)**
- Grain: Individual vendor account
- Primary Key: `vendor_key` (MD5 hash of vendor_id)

#### Source Tables & Join Logic

```sql
-- Base: Vendor Master
FROM {{ ref('stg_sap__lfa1') }} AS lfa1

-- Address Master (1:1 for standard address)
LEFT JOIN {{ ref('stg_sap__adrc') }} AS adrc
    ON lfa1.adrnr = adrc.addrnumber

WHERE lfa1.lifnr IS NOT NULL
```

#### Fields Included

**Keys & Identifiers:**
- **`vendor_key`** (varchar)
  - **Source:** Generated
  - **Logic:** `{{ dbt_utils.generate_surrogate_key(['lfa1.lifnr']) }}`
  - **Type:** Surrogate Key (Primary Key)
  - **Description:** Surrogate/business hash key generated from vendor_id

- **`vendor_id`** (varchar)
  - **Source:** LFA1.LIFNR
  - **Logic:** Passthrough
  - **Type:** Natural Key
  - **Description:** SAP vendor number (LIFNR)

**Vendor Attributes:**
- **`vendor_name`** (varchar)
  - **Source:** LFA1.NAME1
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Vendor name

- **`vendor_type_code`** (varchar)
  - **Source:** LFA1.KTOKK
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Vendor account group (domestic, foreign, service-only, contract-based, intercompany, supplier)

**Address Information:**
- **`address_id`** (varchar)
  - **Source:** LFA1.ADRNR
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Address number linking to ADRC

- **`street`** (varchar)
  - **Source:** ADRC.STREET
  - **Logic:** Passthrough via ADRNR join
  - **Type:** Attribute
  - **Description:** Street from ADRC via ADRNR

- **`city`** (varchar)
  - **Source:** ADRC.CITY1
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** City from ADRC

- **`postal_code`** (varchar)
  - **Source:** ADRC.POST_CODE1
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Postal code from ADRC

- **`country_code`** (varchar)
  - **Source:** ADRC.COUNTRY
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Country key from ADRC

**Contact Information:**
- **`phone_number`** (varchar)
  - **Source:** ADRC.TEL_NUMBER
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Primary telephone number from ADRC

**Status Flags:**
- **`is_blocked`** (boolean)
  - **Source:** LFA1.SPERR
  - **Logic:** `CASE WHEN lfa1.sperr = 'X' THEN TRUE ELSE FALSE END`
  - **Type:** Flag
  - **Description:** True when SPERR = 'X', else false

- **`is_deleted`** (boolean)
  - **Source:** LFA1.LOEVM
  - **Logic:** `CASE WHEN lfa1.loevm = 'X' THEN TRUE ELSE FALSE END`
  - **Type:** Flag
  - **Description:** True when LOEVM = 'X', else false

**Audit Fields:**
- **`record_creation_date`** (date)
  - **Source:** LFA1.ERDAT
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Vendor master creation date

- **`updated_at`** (date)
  - **Source:** LFA1.UPDAT
  - **Logic:** Passthrough
  - **Type:** Attribute
  - **Description:** Last update date from vendor master

---

#### Transformations

1. **Surrogate Key Generation**
   ```sql
   {{ dbt_utils.generate_surrogate_key(['lfa1.lifnr']) }} AS vendor_key
   ```

2. **Boolean Flag Derivations**
   ```sql
   CASE WHEN lfa1.sperr = 'X' THEN TRUE ELSE FALSE END AS is_blocked,
   CASE WHEN lfa1.loevm = 'X' THEN TRUE ELSE FALSE END AS is_deleted
   ```

---

#### Data Quality Checks

**Uniqueness:**
- Ensure one row per `vendor_key` / `vendor_id`

**Completeness:**
- `vendor_id` must not be NULL
- `vendor_name` should not be NULL for active vendors
- Monitor NULL rates for address fields

**Referential Integrity:**
- Validate `address_id` exists in ADRC when not NULL

**Business Logic:**
- Filter deleted vendors in downstream models using `is_deleted = FALSE`
- Filter blocked vendors in active purchasing analysis using `is_blocked = FALSE`

---

## Configuration

```sql
{{
    config(
        materialized='table',
        unique_key='vendor_key',
        tags=['dimension', 'vendor', 'master_data']
    )
}}
```

---

## Model Dependencies

```
stg_sap__lfa1 (Vendor Master)
stg_sap__adrc (Address Master)
    ↓
dim_vendor
```

---

## Special Considerations

### 1. Address Handling
**Current Approach:** Uses standard address from LFA1.ADRNR (one address per vendor)

**Question:** Do we need all addresses for the vendor or just the standard one sent by master vendor table?
- Ideally, dimension should have all addresses
- Need business use case context to determine if multi-address support is required
- If multiple addresses needed, consider creating a separate address bridge table

### 2. Contact Numbers
**Current Approach:** Single phone number from ADRC.TEL_NUMBER

**Challenge:** ADRC → ADR6 is one-to-many (multiple contact numbers per address)
- Current design captures primary phone only
- If multiple contacts needed, consider adding email, fax, mobile fields from ADR6
- May require creating separate contact rows or concatenating contacts

### 3. Vendor Type Enrichment
Consider adding vendor type text description:
```sql
LEFT JOIN stg_sap__t077k AS vendor_type
    ON lfa1.ktokk = vendor_type.ktokk
    AND vendor_type.spras = 'E'
```
Common types: Domestic, Foreign, Service-only, Contract-based, Intercompany, Supplier

### 4. Default Currency
May need LFA1.WAERS (default currency) for vendor-level currency context. Consider adding if needed for reporting.

### 5. Deleted Vendor Handling
Decide whether to include deletion-flagged vendors:
- **Option 1:** Include all vendors with `is_deleted` flag (current approach)
- **Option 2:** Filter out deleted vendors in WHERE clause
- Recommendation: Keep all vendors with flag for historical analysis

---

## Future Enhancements
If needed:
1. **Vendor Type Text:** Add descriptive text for vendor account group (KTOKK)
2. **Multiple Addresses:** Support multiple addresses via bridge table if required
3. **Contact Details:** Add email, fax, mobile from ADR6 if needed
4. **Default Currency:** Add WAERS if currency context is needed
5. **Vendor Classifications:** Add purchasing organization assignments
6. **Payment Terms:** Include payment terms from LFB1 if needed for reporting
7. **Vendor Categories:** Add industry sector, size classifications if available
8. **SCD Type 2:** Currently business only cares about current vendor state. If this changes then SCD Type 2 would be a good addition to the model. That will enable us to answer questions related to vendor changes - "What was Vendor ABC's address/country/ when it supplied to us in 2023?"

