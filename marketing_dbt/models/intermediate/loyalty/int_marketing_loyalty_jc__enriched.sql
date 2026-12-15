{{ config(materialized='ephemeral') }}

-- J.Crew / Factory loyalty tier status per loyalty key (replaces USP_POPULATE_PASSPORT_MARKETING_LOYALTY ->
-- RPT."PASSPORT MARKETING LOYALTY"). Codes: Green 6, Navy 7, Gold 8, no tier 9. See macro marketing_loyalty.
-- RPT."PASSPORT MARKETING" is read from legacy until USP_POPULATE_PASSPORT_MARKETING is migrated.
-- Grain: one row per distinct status combination per loyalty key (legacy SELECT DISTINCT).
{{ marketing_loyalty(
    weekly_tier='fct_customer_weekly_loyalty_tier__jc',
    loyalty_tier='fct_transaction_loyalty_tier__jc',
    marketing=source('edw_marketing_rpt_legacy', 'passport_marketing'),
    customer='dim_passport_customer',
    tiers=[('Green', 6), ('Navy', 7), ('Gold', 8)],
    no_tier=9,
    feb_else=9
) }}
