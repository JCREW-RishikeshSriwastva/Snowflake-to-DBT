-- Loyalty tier combination junk dimension, both programs (replaces USP_POPULATE_CUSTOMER_SNAPSHOT_LOYALTY_TIER_ADHOC
-- -> RPT."Customer - Snapshot_Loyalty_Tier"). Passport tiers coded 6-9, Madewell 1-5.
-- NOTE legacy difference: the procedure was invalid SQL (it selected "LW Loyalty Sub Tier" / "LW Loyalty Tier",
-- which neither CTE produced, with a trailing comma before FROM). They are defined explicitly: lw tier = prior-week
-- tier name, lw sub tier = same with Icon+ -> Icon (design D29).
-- Grain: one row per hash_key_loyalty_tier.
with tiers as (

    {%- for b in ['jc', 'mw'] %}
    select distinct
        '{{ b }}' as program,
        loyalty_tier,
        loyalty_tier_month,
        loyalty_tier_quarter,
        loyalty_tier_year,
        loyalty_tier_year_ly,
        lw_loyalty_tier,
        {{ loyalty_tier_code('loyalty_tier', b) }} as loyalty_tier_week_num,
        {{ loyalty_tier_code('loyalty_tier_month', b) }} as loyalty_tier_month_num,
        {{ loyalty_tier_code('loyalty_tier_quarter', b) }} as loyalty_tier_quarter_num,
        {{ loyalty_tier_code('loyalty_tier_year', b) }} as loyalty_tier_year_num,
        {{ loyalty_tier_code('loyalty_tier_year_ly', b) }} as loyalty_tier_ly_same_num,
        {{ loyalty_tier_code('lw_loyalty_tier', b) }} as lw_loyalty_tier_num
    from {{ ref('fct_transaction_loyalty_tier__' ~ b) }}
    {% if not loop.last %}union all{% endif %}
    {%- endfor %}

)

select distinct
    {{ legacy_hash_key(['loyalty_tier_week_num', 'loyalty_tier_month_num', 'loyalty_tier_quarter_num',
                        'loyalty_tier_year_num', 'loyalty_tier_ly_same_num', 'lw_loyalty_tier_num']) }} as hash_key_loyalty_tier,
    loyalty_tier_week_num as loyalty_tier_week,
    loyalty_tier_month_num as loyalty_tier_month,
    loyalty_tier_quarter_num as loyalty_tier_quarter,
    loyalty_tier_year_num as loyalty_tier_year,
    loyalty_tier_ly_same_num as loyalty_tier_ly_same,
    iff(lw_loyalty_tier = 'Icon+', 'Icon', lw_loyalty_tier) as lw_loyalty_sub_tier,
    iff(lw_loyalty_sub_tier = 'Non-Loyalty', 'Non-Loyalty', 'Loyalty') as lw_loyalty_non_loyalty,
    case
        when program = 'jc' then
            case lw_loyalty_tier when 'Green' then 1 when 'Navy' then 2 when 'Gold' then 3 when 'Non-Loyalty' then 8 else 5 end
        -- NOTE legacy difference: unexpected MW values sort 9 instead of 5, which collided with Star (design D29).
        else case lw_loyalty_tier when 'Insider' then 4 when 'Star' then 5 when 'Icon' then 6 when 'Icon+' then 7 when 'Non-Loyalty' then 8 else 9 end
    end as lw_loyalty_tier_sort
from tiers
