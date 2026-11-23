{{ config(materialized='table') }}

with current_period as (

-- Current fiscal YYYYQ (e.g. 20262 = FY2026 Q2) used for period selection below.
-- Single-row lookup; CROSS JOIN keeps the logic self-contained.

    select to_varchar(year_number) || to_varchar(quarter_number) as current_period
    from {{ ref('dim_retail_calendar') }}
    where date_key = current_date()

),

map_all_periods as (

-- All MAP periods with normalized style key; base for period selection.

    select
        {{ normalize_base_style_id('style_key') }}                          as basestyle_id_norm,
        nullif(trim(color_key), '')                              as color_key,
        trim(to_varchar(period_name))                            as period_name,
        nullif(trim(direct_rollout_code), '')                    as direct_rollout_code,
        nullif(trim(retail_rollout_code), '')                    as retail_rollout_code,
        nullif(trim(custom_group), '')                           as custom_group,
        nullif(trim(custom_attribute_1), '')                     as custom_attribute_1,
        nullif(trim(custom_attribute_2), '')                     as custom_attribute_2,
        nullif(trim(custom_attribute_3), '')                     as custom_attribute_3,
        nullif(trim(custom_attribute_4), '')                     as custom_attribute_4,
        nullif(trim(marketing_strategy), '')                     as marketing_strategy,
        nullif(trim(lifestyle_assortment), '')                   as lifestyle_assortment,
        nullif(trim(climate_assortment_change), '')              as climate_assortment_change,
        nullif(trim(big_idea), '')                               as big_idea
    from {{ ref('stg_edw__t_map_attributes_period') }}

),

map_period_sel as (

-- Period selection rule per style+color:
--   1. Current period (current fiscal YYYYQ) if it exists for this style+color
--   2. Earliest future period (picks upcoming planned attributes)
--   3. Latest past period (fallback when no current or future exists)

    select
        m.basestyle_id_norm,
        m.color_key,
        coalesce(
            max(iff(m.period_name = c.current_period, m.period_name, null)),
            min(iff(m.period_name >  c.current_period, m.period_name, null)),
            max(iff(m.period_name <  c.current_period, m.period_name, null))
        )                                                        as selected_period
    from map_all_periods m
    cross join current_period c
    group by m.basestyle_id_norm, m.color_key

),

map_attrs as (

-- Attributes at the selected period. Source can have multiple scenario rows for the
-- same style+color+period; MAX collapses them to one feed row.

    select
        m.basestyle_id_norm,
        m.color_key,
        max(m.custom_group)                                      as custom_group,
        max(m.custom_attribute_1)                                as custom_attribute_1,
        max(m.custom_attribute_2)                                as custom_attribute_2,
        max(m.custom_attribute_3)                                as custom_attribute_3,
        max(m.custom_attribute_4)                                as custom_attribute_4,
        max(m.marketing_strategy)                                as marketing_strategy,
        max(m.lifestyle_assortment)                              as lifestyle_assortment,
        max(m.climate_assortment_change)                         as climate_assortment_change,
        max(m.big_idea)                                          as big_idea,
        max(m.direct_rollout_code)                               as direct_rollout_code,
        max(m.retail_rollout_code)                               as retail_rollout_code
    from map_all_periods m
    inner join map_period_sel s
        on  m.basestyle_id_norm = s.basestyle_id_norm
        and m.color_key is not distinct from s.color_key
        and m.period_name = s.selected_period
    group by m.basestyle_id_norm, m.color_key

)

select
    basestyle_id_norm,
    color_key,
    custom_group,
    custom_attribute_1,
    custom_attribute_2,
    custom_attribute_3,
    custom_attribute_4,
    marketing_strategy,
    lifestyle_assortment,
    climate_assortment_change,
    big_idea,
    direct_rollout_code,
    retail_rollout_code
from map_attrs
