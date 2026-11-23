# Stored Procedure Inventory

All procedures live in `EDW_MARKETING_PRD.XFRM` and write to `EDW_MARKETING_PRD.RPT` (staging in `TEMP`).
Brand groups: **JCFA** = J.Crew + Factory (`CDP_JC`, Passport loyalty); **MW** = Madewell (`CDP`, Insider loyalty).

| # | File | Procedure | Target table(s) | Load pattern | Business area | Model design |
|---|---|---|---|---|---|---|
| 1 | `DATE.sql` | `USP_POPULATE_DATE` | `RPT.DATE` | Truncate + insert | Calendar | [dim_marketing_date](models/dim_marketing_date.md) |
| 2 | `mastercustomer_ids.sql` | `USP_POPULATE_MASTERCUSTOMER_IDS` | `rpt.mastercustomer_ids` | Append new keys | Customer (shared) | [dim_master_customer_key](models/dim_master_customer_key.md) |
| 3 | `Organization ADHOC.sql` | `USP_POPULATE_ORGANIZATION_ADHOC` | `RPT."Organization ADHOC"` | Rebuild, keys preserved | Store / Organization | [dim_organization](models/dim_organization.md) |
| 4 | `Product.sql` | `USP_POPULATE_PRODUCT_ADHOC` | `rpt."Product"` | Create or replace | Product (JCFA) | [dim_marketing_product](models/dim_marketing_product.md) |
| 5 | `DIM PROMO.sql` | `USP_POPULATE_PROMO_DIMENSION` | `RPT."DIM PROMO"` | Append new keys | Promotion | [dim_promo](models/dim_promo.md) |
| 6 | `GA CHANNEL.sql` | `USP_POPULATE_GA_CHANNEL` | `RPT."GA CHANNEL"` | Append new keys | Marketing channel | [dim_ga_channel](models/dim_ga_channel.md) |
| 7 | `Transaction - Geography Adhoc.sql` | `USP_POPULATE_TRANSACTION_GEOGRAPHY_ADHOC` | `rpt."Transaction - Geography Adhoc"` | Create or replace | Transaction dims | [dim_transaction_geography](models/dim_transaction_geography.md) |
| 8 | `Transaction - Attributes  Adhoc.sql` | `USP_POPULATE_TRANSACTION_ATTRIBUTES_ADHOC` | `RPT."Transaction - Attributes  Adhoc"`, `rpt."Transaction - Payment Method"` | Create or replace | Transaction dims | [dim_transaction_attributes](models/dim_transaction_attributes.md), [dim_transaction_payment_method](models/dim_transaction_payment_method.md) |
| 9 | `Transaction - JCC Adhoc.sql` | `USP_POPULATE_TRANSACTION_JCCC_ADHOC` | `RPT."Transaction - JCC Adhoc"` | Create or replace | Transaction dims (JCCC) | [dim_transaction_jccc](models/dim_transaction_jccc.md) |
| 10 | `Transaction - Loyalty Adhoc.sql` | `USP_POPULATE_TRANSACTION_LOYALTY_ADHOC` | `RPT."Transaction - Loyalty Adhoc"` | Create or replace | Transaction dims (loyalty) | [dim_transaction_loyalty](models/dim_transaction_loyalty.md) |
| 11 | `Transaction - Status Type.sql` | `USP_POPULATE_TRANSACTION_STATUS_TYPE_FINAL_ADHOC` | `RPT."Transaction - Status Type"` | Create or replace | Transaction dims | [dim_transaction_status_type](models/dim_transaction_status_type.md) |
| 12 | `mastercustomer_jc_snapshot_tier.sql` | `USP_POPULATE_PASSPORT_CUSTOMER_TIER` | `rpt.mastercustomer_jc_snapshot_tier`, `rpt.prd_jc_customers_snapshot`, `temp.cdp_jc_customer`, `temp.cdp_jc_mastercustomer` | Delete/insert changed + weekly append | Loyalty (JCFA) | [fact_customer_weekly_loyalty_tier](models/fact_customer_weekly_loyalty_tier.md) |
| 13 | `mastercustomer_snapshot_mw_tier.sql` | `USP_POPULATE_MADEWELL_CUSTOMER_TIER` | `rpt.mastercustomer_snapshot_tier`, `rpt.prd_mw_customers_snapshot`, `temp.cdp_customer`, `temp.cdp_mastercustomer` | Delete/insert changed + weekly append | Loyalty (MW) | [fact_customer_weekly_loyalty_tier](models/fact_customer_weekly_loyalty_tier.md) |
| 14 | `PASSPORT LOYALTY TIER.sql` | `USP_POPULATE_PASSPORT_LOYALTY_TIER` | `RPT."PASSPORT LOYALTY TIER"` | Build in TEMP, swap | Loyalty (JCFA) | [fact_transaction_loyalty_tier](models/fact_transaction_loyalty_tier.md) |
| 15 | `MADEWELL LOYALTY TIER.sql` | `USP_POPULATE_MADEWELL_LOYALTY_TIER` | `RPT."MADEWELL LOYALTY TIER"` | Build in TEMP, swap | Loyalty (MW) | [fact_transaction_loyalty_tier](models/fact_transaction_loyalty_tier.md) |
| 16 | `Customer - Snapshot_Loyalty_Tier.sql` | `USP_POPULATE_CUSTOMER_SNAPSHOT_LOYALTY_TIER_ADHOC` | `RPT."Customer - Snapshot_Loyalty_Tier"` | Create or replace | Loyalty | [dim_loyalty_tier_snapshot](models/dim_loyalty_tier_snapshot.md) |
| 17 | `Adhoc Customer.sql` | `USP_POPULATE_ADHOC_CUSTOMER` | `RPT."Adhoc Customer"`, `RPT."Customer - Store Preference ADHOC"` | Create or replace | Customer (JCFA) | [dim_customer](models/dim_customer.md), [dim_customer_store_preference](models/dim_customer_store_preference.md) |
| 18 | `Adhoc_Customer_MW.sql` | `USP_POPULATE_ADHOC_CUSTOMER_MW` | `RPT."Adhoc_Customer_MW"`, `RPT."Customer - Store Preference MW ADHOC"` | Create or replace | Customer (MW) | [dim_customer](models/dim_customer.md), [dim_customer_store_preference](models/dim_customer_store_preference.md) |
| 19 | `Adhoc_Transaction.sql` | `USP_POPULATE_TRANSACTIONSUMMARY_ADHOC` | `RPT."Adhoc_Transaction"` | Create or replace | Sales (JCFA) | [fact_transaction](models/fact_transaction.md) |
| 20 | `Adhoc_Transaction_MW.sql` | `USP_POPULATE_ADHOC_TRANSACTION_MW` | `RPT."Adhoc_Transaction_MW"` | Create or replace | Sales (MW) | [fact_transaction](models/fact_transaction.md) |
| 21 | `PASSPORT COUPON STATS AND USAGE.sql` | `USP_POPULATE_PASSPORT_COUPON_STATS_AND_USAGE` | `RPT."PASSPORT COUPON STATS AND USAGE"` | Build in TEMP, swap | Loyalty coupons (JCFA) | [fact_coupon_usage](models/fact_coupon_usage.md) |
| 22 | `MADEWELL COUPON STATS AND USAGE.sql` | `USP_POPULATE_MADEWELL_COUPON_STATS_AND_USAGE` | `RPT."MADEWELL COUPON STATS AND USAGE"` | Build in TEMP, swap | Loyalty coupons (MW) | [fact_coupon_usage](models/fact_coupon_usage.md) |
| 23 | `GA4.sql` | `USP_POPULATE_GA4` | `rpt."fact GA4"`, `rpt."Fact Agg - Marketing Channel"`, `rpt."Fact Agg - Item Performance"`, `rpt."fact GA4 View Cart"`, `rpt."Dim Geographic"`, `rpt."Dim Channel"`, `rpt."Dim Device"` | Facts: delete + insert by date window (rows updated today); dims: create or replace | Web analytics (JCFA GA4) | [fact_ga4_session_item](models/fact_ga4_session_item.md), [fact_ga4_marketing_channel_daily](models/fact_ga4_marketing_channel_daily.md), [fact_ga4_item_performance_daily](models/fact_ga4_item_performance_daily.md), [fact_ga4_view_cart](models/fact_ga4_view_cart.md), [dim_ga4_geography](models/dim_ga4_geography.md), [dim_ga4_channel](models/dim_ga4_channel.md), [dim_ga4_device](models/dim_ga4_device.md) |

**Totals:** 23 procedures → 32 persistent RPT target tables (+ 4 TEMP working copies) → 26 logical model designs, plus 1 new model ([dim_transaction_status_type_brand](models/dim_transaction_status_type_brand.md), D20) for fact keys that had no dimension.

## Procedure-to-Model Consolidation

- **Paired brand procedures** (JCFA / MW) with the same logic are documented as one logical model implemented as `__jc` / `__mw` (or `__jc` / `__mw`) DBT models: customer, store preference, transaction, weekly tier, transaction tier, coupon usage.
- **Multi-target procedures** are split: #8 → two dimensions; #17 / #18 → customer + store preference; #12 / #13 → weekly snapshot history (intermediate) + weekly tier fact; #23 → four GA4 facts + three GA4 dimensions.
- **TEMP tables** (`temp.cdp*_customer`, `temp.cdp*_mastercustomer`, `TEMP."…"` swap tables) are not modelled — DBT materializations replace them.

## Referenced but Not Supplied

These are read by supplied procedures but not created by any of them:

| Object | Read by | Resolution |
|---|---|---|
| `rpt.customer_snapshot_tier` | MADEWELL COUPON STATS AND USAGE | Replaced by `fact_customer_weekly_loyalty_tier__mw` (D30, test V7) |
| `rpt.customer_jc_snapshot_tier` | PASSPORT COUPON STATS AND USAGE | Replaced by `fact_customer_weekly_loyalty_tier__jc` (D30, test V7) |
| `RPT."ORGANIZATION SUMMARY"` | Both coupon procedures | Replaced by `dim_organization` (D11, test V6) |
| `RPT."Transaction - Status_Type MW"` | Mentioned in `Adhoc_Transaction_MW` return message only | Built as new model `dim_transaction_status_type_brand` (D20) |
