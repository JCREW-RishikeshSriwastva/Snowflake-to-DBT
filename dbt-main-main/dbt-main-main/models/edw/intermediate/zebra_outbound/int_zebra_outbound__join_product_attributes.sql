{{ 
    
    config(materialized='table') 

}}

with product_spine as (

    select
        basestyle_id_norm,
        generic_id_norm,
        color_code,
        basestyle_id,
        generic_id,
        vendor_id,
        customer,
        new_repeat,
        initial_ticket_price,
        extended_size_name,
        first_md_date_direct,
        last_md_date_direct,
        first_md_date_retail,
        last_md_date_retail
    from {{ ref('int_zebra_outbound__build_product_spine') }}

),

dim_attrs as (

-- Aggregates dim_product from SKU grain to generic_id_norm + color_code grain.
-- Join key is normalized generic_id because for extended size variants (Petite, Tall etc.)
-- style_material_id = the variant's own ID, not the basestyle cm_cdt1.

    select
        {{ normalize_base_style_id('dp.generic_id') }}                      as generic_id_norm,
        nullif(trim(dp.color_code), '')                          as color_code,
        -- Zero-variance attributes at this grain: ANY_VALUE is equivalent to MAX and cheaper
        any_value(dp.base_style_description)                     as base_style_description,
        any_value(dp.color_name)                                 as color_name,
        any_value(dp.generic_id_name)                            as generic_id_name,
        -- MAX chosen for legacy parity (~97% vs MIN ~77%)
        to_varchar(max(dp.created_at_date), 'YYYY-MM-DD')        as created_at_date,
        max(dp.season_year)                                      as season_year,
        max(dp.season_description)                               as season_description,
        any_value(dp.base_style_description)                     as description,
        max(dp.division_group_name)                              as division_group_name,
        max(dp.brand_name)                                       as brand_name,
        max(dp.brand_code)                                       as brand_code,
        max(dp.line)                                             as line,
        max(dp.line_name)                                        as line_name,
        max(dp.division)                                         as division,
        max(dp.division_name)                                    as division_name,
        max(dp.department)                                       as department,
        max(dp.department_name)                                  as department_name,
        max(dp.class)                                            as class,
        max(dp.class_name)                                       as class_name,
        max(dp.subclass)                                         as subclass,
        max(dp.subclass_name)                                    as subclass_name,
        max(dp.season_code)                                      as season_code,
        max(dp.fashion_pyramid)                                  as fashion_pyramid,
        any_value(dp.body_length)                                as body_length,
        any_value(dp.boygirl)                                    as boygirl,
        any_value(dp.color_hue)                                  as color_hue,
        any_value(dp.construction)                               as construction,
        any_value(dp.detail)                                     as detail,
        any_value(dp.dignity)                                    as dignity,
        any_value(dp.denim_wash_heel_mw)                         as denim_wash_heel_mw,
        any_value(dp.franchise)                                  as franchise,
        any_value(dp.hem)                                        as hem,
        any_value(dp.label)                                      as label,
        -- Clean NA/N/C variants to NULL
        case
            when nullif(trim(any_value(dp.technical_desc_line_5)), '') is null then null
            when regexp_like(trim(any_value(dp.technical_desc_line_5)),
                 '^(na|n/a|n\.a|n\?a|n''/a|n/a/|n/c|1)$', 'i') then null
            else trim(any_value(dp.technical_desc_line_5))
        end                                                      as technical_desc_line_5,
        any_value(dp.longevity)                                  as longevity,
        any_value(dp.merchandise_fit)                            as merchandise_fit,
        any_value(dp.neckrise)                                   as neckrise,
        any_value(dp.occasion)                                   as occasion,
        any_value(dp.silhouette_description)                     as silhouette_description,
        any_value(dp.stretch)                                    as stretch,
        any_value(dp.sustainability)                             as sustainability,
        any_value(dp.pattern)                                    as pattern,
        any_value(dp.color_family)                               as color_family,
        any_value(dp.fabric_main)                                as fabric_main,
        any_value(dp.fabric_specific)                            as fabric_specific,
        any_value(dp.charitable)                                 as charitable,
        any_value(dp.sleeve_fit_box)                             as sleeve_fit_box,
        any_value(dp.waist)                                      as waist,
        max(dp.material_category)                                as material_category
    from {{ ref('dim_product') }} dp
    group by
        {{ normalize_base_style_id('dp.generic_id') }},
        nullif(trim(dp.color_code), '')

),

dim_vendor_attrs as (

    -- vendor name against vendor_id is unique in practice; ANY_VALUE keeps one name if client duplicates appear.
    select
        vendor_id,
        any_value(vendor_name) as vendor_name
    from {{ ref('dim_vendor') }}
    group by vendor_id

),

mpa_labels as (

-- Marketplace / collab brand labels. MAX collapses duplicate style_id rows
-- until business confirms a preferred dedup rule. (23 duples out of 12K records in sharepoint file/ inbound db)

    select
        {{ normalize_base_style_id('style_id') }}  as basestyle_id_norm,
        max(label) as mpa_label
    from {{ ref('stg_sharepoint__marketplace_styles') }}
    group by
        {{ normalize_base_style_id('style_id') }}

),

fashion_pyramid_attrs as (

-- Brand + season level classification; provides fashion_bucket, fashion_basic,
-- season_halves, season_quarters and life_weeks.

    select
        brand_id,
        season_id,
        fashion_bucket,
        fashion_basic,
        season_halves,
        season_quarters,
        life_weeks
    from {{ ref('stg_sharepoint__fashion_pyramid') }}

),

collab as (

-- Collaboration flag at style + color grain. Uniqueness enforced in staging 

    select
        {{ normalize_base_style_id('style_id') }} as basestyle_id_norm,
        color_id,
        collaboration
    from {{ ref('stg_sharepoint__brand_collaboration') }}

),

o9_linebuild as (

-- O9 line build start/end weeks; MAX aggregated across planning periods.

    select
        {{ normalize_base_style_id('basestyle_id') }}            as basestyle_id_norm,
        color_code,
        max(direct_start_week)                                   as direct_start_week,
        max(stores_start_week)                                   as stores_start_week,
        max(direct_end_week)                                     as direct_end_week,
        max(stores_end_week)                                     as stores_end_week
    from {{ ref('stg_o9__outbound_linebuild_stylecolor_qtr') }}
    group by
        {{ normalize_base_style_id('basestyle_id') }},
        color_code

),

makt_style_desc_by_basestyle as (

-- Style description fallback: text before first comma from stg_sap__makt.material_name.
-- Used when dim_product.base_style_description is blank.

    select
        {{ normalize_base_style_id('m.material_id') }}                      as basestyle_id_norm,
        max(nullif(trim(split_part(m.material_name, ',', 1)), '')) as style_description
    from {{ ref('stg_sap__makt') }} m
    where m.language_key = 'E'
      and nullif(trim(m.material_name), '') is not null
    group by
        {{ normalize_base_style_id('m.material_id') }}

),

price_position_unpivoted as (

-- Unpivot stg_sharepoint__price_position tiers for class_id + ITP range lookup.
-- This is done to simplify the join condition and avoid case statements.

    select class_id, 'Good'   as price_position, good_min   as min_prc, good_max   as max_prc
    from {{ ref('stg_sharepoint__price_position') }}
    union all
    select class_id, 'Better',                    better_min,             better_max
    from {{ ref('stg_sharepoint__price_position') }}
    union all
    select class_id, 'Best',                      best_min,               best_max
    from {{ ref('stg_sharepoint__price_position') }}

),

t_price_point_lookup as (

    select brand_id, price_point, min_price_point, max_price_point
    from {{ ref('stg_sharepoint__t_price_point') }}

),

itp_canada_by_generic as (

-- Canadian ITP from dim_initial_pricing; BI padding rule: right-5 when length > 5.

    select
        case
            when length(trim(material_id)) > 5 then right(trim(material_id), 5)
            else trim(material_id)
        end                                                      as generic_join_key,
        max(amount)                                              as initial_ticket_price_canada
    from {{ ref('dim_initial_pricing') }}
    where currency = 'CAD'
      and is_latest_current_price = true
    group by generic_join_key

),

pricing_attrs as (

-- Single pass: price_position (class + ITP tier), price_point (brand + ITP range) and
-- Canadian ITP in one join against dim_attrs. Eliminates the three independent CTE joins
-- that previously each re-scanned dim_attrs separately.

    select
        ps.basestyle_id_norm,
        ps.generic_id_norm,
        ps.color_code,
        max(pp.price_position)                                   as price_position,
        max(ppt.price_point)                                     as price_point,
        max(ic.initial_ticket_price_canada)                      as initial_ticket_price_canada
    from product_spine ps
    left join dim_attrs d
        on  ps.generic_id_norm = d.generic_id_norm
        and ps.color_code is not distinct from d.color_code
    left join price_position_unpivoted pp
        on  d.class = pp.class_id
        and coalesce(ps.initial_ticket_price, 0)
            between round(pp.min_prc, 2) and round(pp.max_prc, 2)
    left join t_price_point_lookup ppt
        on  d.brand_code = ppt.brand_id
        and ps.initial_ticket_price
            between ppt.min_price_point and ppt.max_price_point
    left join itp_canada_by_generic ic
        on  case
                when length(trim(ps.generic_id)) > 5 then right(trim(ps.generic_id), 5)
                else trim(ps.generic_id)
            end = ic.generic_join_key
    group by ps.basestyle_id_norm, ps.generic_id_norm, ps.color_code

)

select
    -- 1-11: core identifiers and product keys (display values keep source zero-padding)
    ps.basestyle_id || coalesce(ps.color_code, '')               as base_style_color_id,
    ps.basestyle_id                                              as base_style_id,
    coalesce(
        nullif(trim(d.base_style_description), ''),
        makt.style_description
    )                                                            as base_style_description,
    ps.color_code,
    d.color_name,
    ps.generic_id,
    d.generic_id_name,
    d.created_at_date,
    d.season_year,
    d.season_description,
    coalesce(
        nullif(trim(d.description), ''),
        makt.style_description
    )                                                            as description,
    -- 12-16: pricing and vendor
    ps.initial_ticket_price,
    v.vendor_name,
    d.division_group_name,
    -- CDN image URL; numeric basestyle LPAD5 for path construction
    case d.brand_code
        when '01' then 'https://www.jcrew.com/s7-img-facade/'
            || case
                   when regexp_like(trim(ps.basestyle_id), '^[0-9]+$')
                       then lpad(to_varchar(try_to_number(trim(ps.basestyle_id))), 5, '0')
                   else trim(ps.basestyle_id)
               end
            || '_' || coalesce(ps.color_code, '')
            || '?wid=418&fit=constrain'
        when '02' then 'https://www.jcrew.com/s7-img-facade/'
            || case
                   when regexp_like(trim(ps.basestyle_id), '^[0-9]+$')
                       then lpad(to_varchar(try_to_number(trim(ps.basestyle_id))), 5, '0')
                   else trim(ps.basestyle_id)
               end
            || '_' || coalesce(ps.color_code, '')
            || '?wid=418&fit=constrain'
        when '03' then 'https://www.madewell.com/images/madewell/'
            || case
                   when regexp_like(trim(ps.basestyle_id), '^[0-9]+$')
                       then lpad(to_varchar(try_to_number(trim(ps.basestyle_id))), 5, '0')
                   else trim(ps.basestyle_id)
               end
            || '_' || coalesce(ps.color_code, '')
            || '?wid=418&fit=constrain'
        else null
    end                                                          as style_color_image,
    pri.initial_ticket_price_canada,
    -- 17-27: merchandise hierarchy
    d.brand_name,
    d.line,
    d.line_name,
    d.division,
    d.division_name,
    d.department,
    d.department_name,
    d.class,
    d.class_name,
    d.subclass,
    d.subclass_name,
    -- 28-35: season and fashion attributes
    ps.extended_size_name,
    d.season_code,
    fp.fashion_basic,
    d.fashion_pyramid,
    fp.fashion_bucket,
    fp.season_halves,
    fp.season_quarters,
    fp.life_weeks,
    -- 36-43: MAP planning attributes
    mp.custom_group,
    mp.custom_attribute_1,
    mp.custom_attribute_2,
    mp.custom_attribute_3,
    mp.custom_attribute_4,
    mp.marketing_strategy,
    mp.lifestyle_assortment,
    mp.climate_assortment_change,
    -- 44-73: product style attributes
    d.body_length,
    d.boygirl,
    d.color_hue,
    d.construction,
    ps.customer,
    d.detail,
    d.dignity,
    d.denim_wash_heel_mw,
    d.franchise,
    d.hem,
    -- Label: MPA marketplace/collab label takes priority; fall back to dim_product
    coalesce(mpa.mpa_label, d.label)                             as label,
    d.technical_desc_line_5,
    d.longevity,
    d.merchandise_fit,
    d.neckrise,
    d.occasion,
    d.silhouette_description,
    d.stretch,
    d.sustainability,
    pri.price_point,
    d.pattern,
    pri.price_position,
    mp.direct_rollout_code,
    mp.retail_rollout_code,
    d.color_family,
    d.fabric_main,
    d.fabric_specific,
    d.charitable,
    d.sleeve_fit_box,
    d.waist,
    -- 74-80: MAP big idea, new/repeat, collaboration, O9 weeks
    mp.big_idea,
    ps.new_repeat,
    collab.collaboration,
    o9lb.direct_start_week,
    o9lb.stores_start_week,
    o9lb.direct_end_week,
    o9lb.stores_end_week,
    -- 81-86: material category, markdown dates, file timestamp
    d.material_category,
    ps.first_md_date_direct,
    ps.last_md_date_direct,
    ps.first_md_date_retail,
    ps.last_md_date_retail,
    convert_timezone('America/New_York', current_timestamp())    as updated_at

from product_spine ps

left join dim_vendor_attrs v
    on ps.vendor_id = v.vendor_id

left join dim_attrs d
    on ps.generic_id_norm = d.generic_id_norm
    and ps.color_code is not distinct from d.color_code

left join mpa_labels mpa
    on ps.basestyle_id_norm = mpa.basestyle_id_norm

left join makt_style_desc_by_basestyle makt
    on ps.basestyle_id_norm = makt.basestyle_id_norm

left join {{ ref('int_zebra_outbound__resolve_map_periods') }} mp
    on  ps.basestyle_id_norm = mp.basestyle_id_norm
    and ps.color_code is not distinct from mp.color_key

left join fashion_pyramid_attrs fp
    on d.brand_code   = fp.brand_id
    and d.season_code = fp.season_id

left join collab
    on ps.basestyle_id_norm = collab.basestyle_id_norm
    and ps.color_code is not distinct from collab.color_id

left join o9_linebuild o9lb
    on ps.basestyle_id_norm = o9lb.basestyle_id_norm
    and ps.color_code is not distinct from o9lb.color_code

left join pricing_attrs pri
    on ps.basestyle_id_norm = pri.basestyle_id_norm
    and ps.generic_id_norm  = pri.generic_id_norm
    and ps.color_code is not distinct from pri.color_code
