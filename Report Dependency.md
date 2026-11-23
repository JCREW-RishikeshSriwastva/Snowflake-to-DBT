# Report Upstream Table Dependencies

This document maps each report to its upstream tables. Table identifiers are preserved as provided.

## Acquisition Report
- `loyalty.jc_prd.prd_jc_customers`
- `loyalty.mw_prd.prd_mw_customers`
- `loyalty.jc_prd.prd_jc_delete`
- `loyalty.jc_prd.prd_jc_merge`
- `cdp_prod.raw.jc_sendjobs`
- `cdp_prod.raw.jc_bounces`
- `cdp_prod.raw.fa_sendjobs`
- `cdp_prod.raw.fa_bounces`
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Full Price Customer
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Mon Biz
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp.public.productsummary`
- `cdp.public.productcategorysummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `cdp_jc.public.productsummary`
- `cdp_jc.public.productcategorysummary`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `EDWPRD.RPT."Date Exp"`

## Promotion Engagement
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp.public.productsummary`
- `cdp.public.productcategorysummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `CDP.PUBLIC.TRANSACTIONITEMMESSAGEXREF`
- `CDP_JC.PUBLIC.TRANSACTIONITEMMESSAGEXREF`
- `cdp_jc.public.productsummary`
- `cdp_jc.public.productcategorysummary`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Acquisition and Retention
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp.public.productsummary`
- `cdp.public.productcategorysummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `cdp_jc.public.productsummary`
- `cdp_jc.public.productcategorysummary`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## GA Channel
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `EDWPRD.RPT.LOCATION`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Store Insights
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Coupon Status and Usage Report
- `LOYALTY.JC_PRD.PRD_JC_COUPONS`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `LOYALTY.JC_PRD.T_LOY_TRANS_REWARDS`
- `LOYALTY.MW_PRD.PRD_MW_EVENTS`
- `LOYALTY.JC_PRD.PRD_JC_EVENTS`
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Loyalty Customer by Tier
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Reward Analysis
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `loyalty.mw_prd.prd_mw_coupons`
- `loyalty.jc_prd.prd_jc_coupons`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Loyalty Transaction By Tier
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Promo Code Usage
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `CDP.PUBLIC.TRANSACTIONITEMMESSAGEXREF`
- `CDP_JC.PUBLIC.TRANSACTIONITEMMESSAGEXREF`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Adhoc Reporting
- `salesforce.sfc_core.contact`
- `cdp_jc.public.mastercustomer`
- `loyalty.jc_prd.prd_jc_customers`
- `loyalty.mw_prd.prd_mw_customers`
- `loyalty.jc_prd.prd_jc_delete`
- `loyalty.jc_prd.prd_jc_merge`
- `cdp_prod.raw.jc_sendjobs`
- `cdp_prod.raw.jc_bounces`
- `cdp_prod.raw.fa_sendjobs`
- `cdp_prod.raw.fa_bounces`
- `cdp.public.mastercustomer`
- `ds.public.jcfa_tu_demos`
- `ds_dev.joan.zip_dma_cell`
- `cdp.public.address`
- `cdp_jc.public.address`
- `cdp.public.customersummary`
- `cdp.public.transactionsummary`
- `cdp.public.organizationsummary`
- `cdp.public.productsummary`
- `cdp.public.productcategorysummary`
- `cdp.public.TRANSACTIONITEMMESSAGEXREF`
- `cdp_jc.public.customersummary`
- `cdp_jc.public.transactionsummary`
- `cdp_jc.public.organizationsummary`
- `cdp_jc.public.productsummary`
- `cdp_jc.public.productcategorysummary`
- `cdp_jc.public.TRANSACTIONITEMMESSAGEXREF`
- `prod_datastore.ga4.dim_item_jc`
- `prod_datastore.ga4.dim_session_jc`
- `prod_datastore.ga4.fact_session_jc`
- `prod_datastore.ga4.item_performance_jc`
- `prod_datastore.ga4.fact_event_jc`
- `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT`
- `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT`
- `EDWPRD.RPT.LOCATION`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`

## Store Omni Dashboard
- `EDWPRD.RPT.ASSOCIATE`
- `EDWPRD.RPT.JCCC`
- `EDWPRD.RPT.LOCATION`
- `EDWPRD.RPT.POS`
- `EDWPRD.RPT.TRAFFIC`
- `EDWPRD.RPT.XTD`
- `EDWPRD.RPT."Date Exp"`
