{{ config(materialized='ephemeral') }}

-- Madewell loyalty tier status per loyalty key (replaces USP_POPULATE_MADEWELL_MARKETING_LOYALTY ->
-- RPT."MADEWELL MARKETING LOYALTY"). Codes: Insider 1, Star 2, Icon 3, Icon+ 4, no tier 5. See macro marketing_loyalty.
-- RPT."MADEWELL MARKETING" is read from legacy until USP_POPULATE_MADEWELL_MARKETING is migrated.
-- Grain: one row per distinct status combination per loyalty key (legacy SELECT DISTINCT).
{{ marketing_loyalty(
    weekly_tier='fct_customer_weekly_loyalty_tier__mw',
    loyalty_tier='fct_transaction_loyalty_tier__mw',
    marketing=source('edw_marketing_rpt_legacy', 'madewell_marketing'),
    customer='dim_madewell_customer',
    tiers=[('Insider', 1), ('Star', 2), ('Icon', 3), ('Icon+', 4)],
    no_tier=5,
    feb_else=none
) }}
