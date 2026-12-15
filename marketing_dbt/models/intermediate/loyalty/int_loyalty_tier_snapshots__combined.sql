{{ config(materialized='ephemeral') }}

-- Loyalty tier combination junk dimension, both programs (replaces USP_POPULATE_ADHOC_CUSTOMER_SNAPSHOT_LOYALTY_TIER ->
-- RPT."Customer - Snapshot_Loyalty_Tier"). Follows the deployed procedure: Passport (J.Crew) tiers coded 6-9 with
-- Brand 2, Madewell tiers coded 1-5 with Brand 1. Reads the two loyalty tier tables (Passport / Madewell Loyalty Tier).
-- Grain: one row per hash_key_loyalty_tier x brand attributes (the hash covers the six tier codes).
with tiers as (

    {%- for b in ['jc', 'mw'] %}
    select distinct
        {{ 2 if b == 'jc' else 1 }} as brand,
        loyalty_tier as loyalty_tier_week,
        loyalty_tier_month,
        loyalty_tier_quarter,
        loyalty_tier_year,
        loyalty_tier_year_ly as loyalty_tier_ly_same,
        lw_loyalty_tier,
        {% if b == 'jc' %}{% set sub = "case {c} when 'Green' then 'Green' when 'Navy' then 'Navy' when 'Gold' then 'Gold' else 'Non-Loyalty' end" %}{% else %}{% set sub = "case {c} when 'Insider' then 'Insider' when 'Star' then 'Star' when 'Icon' then 'Icon' when 'Icon+' then 'Icon' else 'Non-Loyalty' end" %}{% endif %}
        {{ sub.format(c='loyalty_tier') }} as loyalty_sub_tier_week,
        {{ sub.format(c='loyalty_tier_month') }} as loyalty_sub_tier_month,
        {{ sub.format(c='loyalty_tier_quarter') }} as loyalty_sub_tier_quarter,
        {{ sub.format(c='loyalty_tier_year') }} as loyalty_sub_tier_year,
        {{ sub.format(c='lw_loyalty_tier') }} as lw_loyalty_sub_tier,
        {{ loyalty_tier_code('loyalty_tier', b) }} as loyalty_tier_week_num,
        {{ loyalty_tier_code('loyalty_tier_month', b) }} as loyalty_tier_month_num,
        {{ loyalty_tier_code('loyalty_tier_quarter', b) }} as loyalty_tier_quarter_num,
        {{ loyalty_tier_code('loyalty_tier_year', b) }} as loyalty_tier_year_num,
        {{ loyalty_tier_code('loyalty_tier_year_ly', b) }} as loyalty_tier_ly_same_num,
        {{ loyalty_tier_code('lw_loyalty_tier', b) }} as lw_loyalty_tier_num,
        {% if b == 'jc' %}
        case lw_loyalty_tier when 'Green' then 1 when 'Navy' then 2 when 'Gold' then 3 when 'Non-Loyalty' then 8 else 5 end
        {%- else %}
        case lw_loyalty_tier when 'Insider' then 4 when 'Star' then 5 when 'Icon' then 6 when 'Icon+' then 7 when 'Non-Loyalty' then 8 else 5 end
        {%- endif %} as lw_loyalty_tier_sort
    from {{ ref('fct_transaction_loyalty_tier__' ~ b) }}
    {% if not loop.last %}union{% endif %}
    {%- endfor %}

)

select distinct
    {{ legacy_hash_key(['loyalty_tier_week_num', 'loyalty_tier_month_num', 'loyalty_tier_quarter_num',
                        'loyalty_tier_year_num', 'loyalty_tier_ly_same_num', 'lw_loyalty_tier_num']) }} as hash_key_loyalty_tier,
    loyalty_tier_week_num,
    lw_loyalty_tier_num,
    loyalty_tier_month_num,
    loyalty_tier_quarter_num,
    loyalty_tier_year_num,
    loyalty_tier_ly_same_num,
    loyalty_tier_week,
    lw_loyalty_tier,
    loyalty_tier_month,
    loyalty_tier_quarter,
    loyalty_tier_year,
    loyalty_tier_ly_same,
    loyalty_sub_tier_week,
    loyalty_sub_tier_month,
    loyalty_sub_tier_quarter,
    loyalty_sub_tier_year,
    lw_loyalty_sub_tier,
    iff(lw_loyalty_sub_tier = 'Non-Loyalty', 'Non-Loyalty', 'Loyalty') as lw_loyalty_non_loyalty,
    iff(loyalty_tier_week = 'Non-Loyalty', 'Non-Loyalty', 'Loyalty') as loyalty_non_loyalty,
    lw_loyalty_tier_sort,
    brand
from tiers
