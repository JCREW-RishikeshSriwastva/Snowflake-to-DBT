# J.Crew / Factory CDP source replacement: `CDP_JC.PUBLIC` -> `PROD_DATASTORE`

Scope (2026-12-17): only columns consumed by intermediate or mart models, including joins, filters, expressions,
macros and hooks. Staging aliases trace lineage; projection in staging alone does not qualify. Comparison keys
are not counted unless consumed downstream. Counts and key comparisons are from the original analysis.

## 1. Summary

| Old table (`CDP_JC.PUBLIC`) | New table | Key | Rows old / new | Key match | Missing columns (used downstream) |
|---|---|---|---|---|---|
| `CUSTOMER` | `PROD_DATASTORE.INT_CDP.INT_CDP__JC_CUSTOMER` | `id` -> `customer_id` | 226,274,633 / 242,153,704 | see 3.1 | `c_loyaltysignupdate` |
| `MASTERCUSTOMER` | `PROD_DATASTORE.CDP.JCREW_CDP_MASTER_CUSTOMER` | `customerid` -> `customer_id` | 226,274,633 / 225,855,244 | 208,569,002 pairs | none |
| `CUSTOMERSUMMARY` | `PROD_DATASTORE.CDP.JCREW_CDP_CUSTOMER_SUMMARY` | `mastercustomerid` | 87,180,150 / 86,676,693 | 83,625,232 | `buyeridentification`, `closeststore`, `closeststoredistancegroup`, `primaryorganization`, `primarystore` |
| `TRANSACTIONSUMMARY` | `PROD_DATASTORE.CDP.JCREW_CDP_TRANSACTION_SUMMARY` | `id` (comparison only) | 130,919,486 / 130,919,486 (since 2025-01-01) | 130,919,486 (100%) | `mastercustomertransactionsequence`, `c_statustype`, `c_statustypefm`, `c_statustypefq`, `c_statustypefy`, `c_statustypebrand`, `c_statustypebrandfm`, `c_statustypebrandfq`, `c_statustypebrandfy`, `c_offersredeemedflag`, `c_cobrandflag` |
| `ORGANIZATIONSUMMARY` | `PROD_DATASTORE.CDP.JCREW_CDP_ORGANIZATION_SUMMARY` | `id` -> `store_id` | 905 / 905 | 905 (100%) | none; `level1name`, `type`, `status` need review (3.5) |
| `PRODUCTSUMMARY` | `PROD_DATASTORE.CDP.JCREW_CDP_PRODUCT_SUMMARY` | `id` -> `product_id` | 6,567,731 / 6,566,661 | 6,566,661 | none; hash inputs differ (3.6) |
| `PRODUCTCATEGORYXREF` | `PROD_DATASTORE.CDP.JCREW_CDP_PRODUCT_CATEGORY_XREF` | (`productid`, `productcategoryid`) | 6,567,714 / 6,566,661 | 6,566,639 | none |
| `PRODUCTCATEGORYSUMMARY` | `PROD_DATASTORE.CDP.JCREW_CDP_PRODUCT_CATEGORY_SUMMARY` | `id` -> `product_category_id` | 2,155 / 2,099 | 2,099 | none |

**134 downstream source columns: 117 mapped, 17 missing.** A mapped name does not guarantee identical values.

## 2. Blocking findings

1. **Transaction status types are missing.** All 8 status columns (`c_statustype`, `c_statustypefm/fq/fy` and the
   brand-level `c_statustypebrand`, `c_statustypebrandfm/fq/fy`) don't exist in the new transaction table. In the old
   table they are populated on 97.3% of 2025+ rows (127,385,119 / 130,919,486). They drive the status-type and
   brand-status dimensions, `fct_transaction__jc`, coupon usage, JCCC usage and both JC business monthly summaries.
2. **`mastercustomertransactionsequence` is missing.** The loyalty-tier-at-transaction join
   (`int_transaction_loyalty_tiers_jc__derived`, `int_transactions_jc__enriched`) depends on it. The MW analysis showed
   it can't be rebuilt from timestamp order (8% match), so the CDP rule is needed.
3. **Transaction `c_cobrandflag` is missing.** It drives `jccc_card_used`, tender classification and coupon usage
   (old values `0`/`1`, non-null on 13,796,683 rows). Coupon partner IDs come from `CUSTOMERSUMMARY`.
   Transaction `c_plccflag` is present and matches
   99.4% (130,145,493 / 130,919,486).
4. **`c_offersredeemedflag` is missing.** It's used in the loyalty junk-dimension hash; the MW test showed it can't
   be derived from `c_offersredeemed` (36% match).
5. **Customer-summary attributes are missing.** `buyeridentification` (`Identified` / `Unidentified`), `primarystore`,
   `primaryorganization`, `closeststore` and `closeststoredistancegroup` don't exist in the new customer summary.
   `buyeridentification` filters every J.Crew business transaction (`int_business_transactions_jc__enriched`) and sets
   the buyer flag in `int_transactions_jc__enriched`; the store columns drive customer store preferences. The new table
   has brand-level alternatives (`c_closeststorejc/fa`, `c_primaryphysicalstorejc/fa`, `c_distancetocloseststorejc/fa`)
   that are already in staging, but no combined equivalents.
6. **Master-customer resolution differs.** The new master table has 86.68M distinct `mastercustomerid` vs 87.18M old.
   495,531 old customer ids are absent and 17,210,100 (7.6%) are mapped to a different master id. 15.6% of 2025+
   transactions (20,421,127 / 130,919,486) carry a different `mastercustomerid`. Reconcile affected keys before switching.
7. **The new customer table is not unique on `customer_id`.** It has 16,298,460 duplicate rows. Deduplicating with
   `row_number() over (partition by customer_id order by customer_sorting_order)` leaves 225,855,244 rows, exactly the
   new master-customer row count. The owner should confirm the dedup rule.

## 3. Column mapping

**Same** and **Renamed** describe column names, not value parity. **Transform** requires recoding or null handling.
**Missing** means no equivalent was identified at the required grain. Evidence distinguishes schema matches from
value comparisons. Target names were checked against Snowflake metadata. All **Used** rows refer to intermediate or mart usage.

### 3.1 `CUSTOMER` -> `INT_CDP__JC_CUSTOMER`

Downstream reads only `id`, `c_loyaltyid`, `c_loyaltysignupdate`, `email`.

| Old column | New column | Status | Used | Evidence / note |
|---|---|---|---|---|
| `id` | `customer_id` | Renamed | Yes | 242,076,625 joined rows (incl. duplicates); dedup required (finding 7). `source_customer_id` is a hash, 0 matches |
| `c_loyaltyid` | `loyalty_id` | Renamed | Yes | 238,092,809 / 242,076,625 equal (98.4%) |
| `c_loyaltysignupdate` | — | **Missing** | Yes | Used for min/max sign-up date per master customer (`int_transactions_jc__enriched.signup_range`). Nearest: `JCREW_CDP_CUSTOMER_SUMMARY.c_loyaltysignupdate`, one value per master customer, so min and max would always be equal |
| `email` | `email` | Same | Yes | 241,961,538 / 242,076,625 equal (case-insensitive); used for the JCCC email capture flag |

### 3.2 `MASTERCUSTOMER` -> `JCREW_CDP_MASTER_CUSTOMER`

| Old column | New column | Status | Used | Evidence / note |
|---|---|---|---|---|
| `customerid` | `customer_id` | Renamed | Yes | Unique in both. 495,531 old ids absent in new |
| `mastercustomerid` | `mastercustomerid` | Same name, values differ | Yes | 17,210,100 customers re-pointed to another master id (finding 6) |

### 3.3 `CUSTOMERSUMMARY` -> `JCREW_CDP_CUSTOMER_SUMMARY`

45 downstream columns: 40 same-name targets and 5 missing. Coverage: 83,625,232 of 87,180,150 old master customers (95.9%).

| Old column | New column | Status | Used | Evidence / note |
|---|---|---|---|---|
| `mastercustomerid`, `email`, `emailstatus`, `donotemail`, `c_donotemailjc`, `c_donotemailfa` | same | Same | Yes | Names only |
| `c_loyaltyid`, `c_loyaltyflag`, `c_loyaltytier`, `c_rewarddollarsavailable`, `c_lastredemptiondate`, `c_employeeflag`, `c_employeestartdate`, `c_employeeenddate`, `c_suspectflag` | same | Same | Yes | Names only |
| `c_plccsignupdate`, `c_plccclosedate`, `c_plccpartnerid`, `c_cobrandsignupdate`, `c_cobrandclosedate`, `c_cobrandpartnerid` | same | Same | Yes | Names only; coupon usage reads both partner IDs here |
| `c_closeststorefa`, `c_distancetocloseststorejc`, `c_distancetocloseststorefa`, `c_primaryphysicalstorejc`, `c_primaryphysicalstorefa` | same | Same | Yes | Names only; store preferences |
| `c_dschurnsegmentjc`, `c_dschurnsegmentfa`, `c_dsdiscountsensitivitysegmentjc`, `c_dsdiscountsensitivitysegmentfa`, `c_dsdepartmentaffinity1jc`, `c_dsdepartmentaffinity2jc`, `c_dsdepartmentaffinity3jc`, `c_dsdepartmentaffinity1fa`, `c_dsdepartmentaffinity2fa`, `c_dsdepartmentaffinity3fa` | same | Same | Yes | Names only |
| `c_loyaltysignupdate` | `c_loyaltysignupdate` | Same (time shifted) | Yes | 99.1% same calendar date; 23,081,606 differ only in time. Different dates can affect signup logic |
| `c_plccflag` | `c_plccflag` | Same | Yes | 83,434,583 / 83,625,232 equal (99.8%) |
| `c_cobrandflag` | `c_cobrandflag` | Same | Yes | 83,533,679 / 83,625,232 equal (99.9%) |
| `c_closeststorejc` | `c_closeststorejc` | Same | Yes | 69,750,671 / 83,625,232 equal (83.4%); affects store hash and closest-store output |
| `buyeridentification` | — | **Missing** | Yes | Finding 5. Filters J.Crew business transactions to `Identified` buyers |
| `primarystore` | — | **Missing** | Yes | Brand-level `c_primaryphysicalstorejc` / `c_primaryphysicalstorefa` exist |
| `primaryorganization` | — | **Missing** | Yes | |
| `closeststore` | — | **Missing** | Yes | Brand-level `c_closeststorejc` / `c_closeststorefa` exist |
| `closeststoredistancegroup` | — | **Missing** | Yes | Brand-level `c_distancetocloseststorejc` / `fa` exist (numeric distance, not a group) |

### 3.4 `TRANSACTIONSUMMARY` -> `JCREW_CDP_TRANSACTION_SUMMARY`

49 downstream columns: 38 same-name targets and 11 missing. The 2025+ key comparison is not a value-parity test.

| Old column | New column | Status | Used | Evidence / note |
|---|---|---|---|---|
| `transactiontimestampfk`, `sourcetransactionitemnumber`, `transactionid`, `organizationid`, `productid`, `subtype`, `customerid`, `transactiondate`, `transactiontimestamp` | same | Same | Yes | Names only |
| `quantity`, `salerevenue`, `discount`, `costbasis`, `tax`, `shippingrevenue`, `shippingcost`, `otherrevenue`, `othercost` | same | Same | Yes | Names only |
| `c_loyaltypointsearned`, `c_loyaltytier`, `c_loyaltyflag`, `c_loyaltypointsredeemed`, `c_loyaltypointsredeemedflag`, `c_rewardsredeemed`, `c_rewardsredeemedflag`, `c_rewardscodes`, `c_offersposcodes` | same | Same | Yes | Names only |
| `c_devicetype`, `c_fpmditem`, `c_billingaddress`, `c_directreturnstore`, `c_lasttouchchannel`, `c_campaign`, `c_initiative`, `c_source` | same | Same | Yes | Names only |
| `c_plccflag` | `c_plccflag` | Same | Yes | 130,145,493 / 130,919,486 equal (99.4%) |
| `c_offersredeemed` | `c_offersredeemed` | Same | Yes | 130,915,021 / 130,919,486 equal |
| `mastercustomerid` | `mastercustomerid` | Same name, values differ | Yes | 110,498,359 / 130,919,486 equal (84.4%); finding 6 |
| `mastercustomertransactionsequence` | — | **Missing** | Yes | Finding 2 |
| `c_statustype` | — | **Missing** | Yes | Finding 1 |
| `c_statustypefm` | — | **Missing** | Yes | Finding 1 |
| `c_statustypefq` | — | **Missing** | Yes | Finding 1 |
| `c_statustypefy` | — | **Missing** | Yes | Finding 1 |
| `c_statustypebrand` | — | **Missing** | Yes | Finding 1 |
| `c_statustypebrandfm` | — | **Missing** | Yes | Finding 1; drives the JC business monthly summaries |
| `c_statustypebrandfq` | — | **Missing** | Yes | Finding 1 |
| `c_statustypebrandfy` | — | **Missing** | Yes | Finding 1 |
| `c_offersredeemedflag` | — | **Missing** | Yes | Finding 4 |
| `c_cobrandflag` | — | **Missing** | Yes | Finding 3 |

### 3.5 `ORGANIZATIONSUMMARY` -> `JCREW_CDP_ORGANIZATION_SUMMARY`

| Old column | New column | Status | Used | Evidence / note (905 joined) |
|---|---|---|---|---|
| `id` | `store_id` | Renamed | Yes | 905 / 905 |
| `level1name` | `brand` | Transform | Yes | `JCrew` -> `JCREW`, `Factory` -> `FACTORY`; 905 / 905 equal ignoring case. Downstream `case level1name when 'JCrew' / 'Factory'` needs recoding |
| `c_brand` | `brand_code` | Renamed | Yes | Old values are codes (`JC`, `FA`), same as `brand_code`; `brand` holds names (`JCREW`, `FACTORY`), 0 / 905 equal |
| `level1code` | `brand_code` | Renamed | Yes | `JC` / `FA`, 905 / 905 |
| `level3name` | `name` | Renamed | Yes | 902 / 905 |
| `type` | `store_type` | Transform | Yes | `Physical`->`PHYSICAL`, `Digital`->`DIGITAL`, `Other`->`OTHER`, some `Physical`->`WAREHOUSE`; 891 / 905 equal ignoring case |
| `status` | `status` | Transform | Yes | 904 / 905 equal; one `CLOSED` store is NULL in new. Values `open` / `CLOSED` keep old casing |
| `c_storeopendate` | `store_open_date` | Renamed | Yes | 898 / 905 |
| `city`, `state`, `country` | same | Same | Yes | Names only |
| `zip` | `zip` | Same | Yes | 884 / 905 |

### 3.6 `PRODUCTSUMMARY` -> `JCREW_CDP_PRODUCT_SUMMARY`

All 13 non-ID attributes feed the shared product hash. New comparisons for image, color and the eight `c_` fields
use `EQUAL_NULL` on matching product IDs (both NULL counts as equal). Other figures are from the original analysis.

| Old column | New column | Status | Used | Evidence / note (6,566,661 joined) |
|---|---|---|---|---|
| `id` | `product_id` | Renamed | Yes | 6,566,661 / 6,567,731 old ids present |
| `brandname` | `brand` | Renamed | Yes | 6,566,640 equal; a few `JCREW` products are NULL or `9999` in new |
| `description` | `product_description` | Renamed | Yes | 6,439,786 equal (98.1%); feeds product hash, so changed rows get new hash keys |
| `parentproductid` | `parent_product_id` | Renamed | Yes | 6,564,460 equal |
| `imageurl` | `image_url` | Renamed | Yes | 6,566,640 equal (null-safe) |
| `color` | `color` | Same | Yes | 4,003,899 equal (null-safe) |
| `c_pattern` | `pattern` | Renamed | Yes | 6,554,623 equal (null-safe) |
| `c_label` | `label` | Renamed | Yes | 6,552,045 equal (null-safe) |
| `c_construction` | `construction` | Renamed | Yes | 6,554,814 equal (null-safe) |
| `c_occasion` | `occasion` | Renamed | Yes | 6,552,635 equal (null-safe) |
| `c_sustainability` | `sustainability` | Renamed | Yes | 6,520,579 equal (null-safe) |
| `c_priceposition` | `price_position` | Renamed | Yes | 5,528,902 equal (null-safe) |
| `c_merchfit` | `merch_fit` | Renamed | Yes | 4,506,165 equal (null-safe) |
| `c_marketplaceflag` | `marketplace_flag` | Renamed | Yes | 6,566,640 equal (null-safe) |

### 3.7 `PRODUCTCATEGORYXREF` -> `JCREW_CDP_PRODUCT_CATEGORY_XREF`

| Old column | New column | Status | Used | Evidence / note |
|---|---|---|---|---|
| `productid` | `product_id` | Renamed | Yes | (product, category) pairs: 6,566,639 / 6,566,661 new rows match |
| `productcategoryid` | `product_category_id` | Renamed | Yes | |

### 3.8 `PRODUCTCATEGORYSUMMARY` -> `JCREW_CDP_PRODUCT_CATEGORY_SUMMARY`

| Old column | New column | Status | Used | Evidence / note (2,099 joined) |
|---|---|---|---|---|
| `id` | `product_category_id` | Renamed | Yes | 2,099 / 2,155 old ids present |
| `level1name` | `division_name` | Renamed | Yes | 2,099 / 2,099 |
| `level2name` | `line_name` | Renamed | Yes | 2,099 / 2,099 |
| `level3name` | `department_name` | Renamed | Yes | 2,099 / 2,099 |
| `level4name` | `class_name` | Renamed | Yes | 2,099 / 2,099 |
| `level5name` | `subclass_name` | Renamed | Yes | 2,099 / 2,099 |

## 4. Next steps

1. Ask the CDP source owner for the 8 status-type columns, `mastercustomertransactionsequence`,
   `c_offersredeemedflag`, `c_cobrandflag` on transactions, a customer-level loyalty sign-up date, and the five
   missing customer summary fields in finding 5, or for the rules to rebuild them.
2. Confirm the `INT_CDP__JC_CUSTOMER` dedup rule and whether the new master-customer resolution is intended.
3. Confirm organization brand, store type and status rules, especially `WAREHOUSE` and NULL status.
4. Reconcile store and product hash inputs, especially `c_closeststorejc`, `color`, `c_merchfit` and `c_priceposition`.
5. Validate the remaining name-only matches and compare intermediate and mart results before switching.
