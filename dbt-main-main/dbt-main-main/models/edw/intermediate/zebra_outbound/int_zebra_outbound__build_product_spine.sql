{{ config(materialized='table') }}

with pricing_md_by_material as (

-- Material-grain markdown dates from t_pricing; joined below to roll up to feed grain.
-- Kept as a CTE here so stg_edw__t_product is scanned only once for both spine and dates.

    select
        pr.material_id,
        min(case
            when pr.distribution_channel in ('I0','M1','M4','I4','M6','I6')
            then pr.valid_from
        end)                                                 as first_md_date_direct,
        max(case
            when pr.distribution_channel in ('I0','M1','M4','I4','M6','I6')
            then pr.valid_from
        end)                                                 as last_md_date_direct,
        min(case
            when pr.distribution_channel in ('R3','F4','R6')
            then pr.valid_from
        end)                                                 as first_md_date_retail,
        max(case
            when pr.distribution_channel in ('R3','F4','R6')
            then pr.valid_from
        end)                                                 as last_md_date_retail
    from {{ ref('stg_edw__t_pricing') }} pr
    where pr.markdown_status = 'M'
    group by pr.material_id

)

select
    -- Grain keys (norm strips leading zeros for joins; display keeps source padding)
    {{ normalize_base_style_id('tp.cm_cdt1') }}                          as basestyle_id_norm,
    {{ normalize_base_style_id('tp.generic_id') }}                       as generic_id_norm,
    tp.color_code                                             as color_code,
    -- Display IDs: prefer the longer (zero-padded) source value when both forms appear
    max_by(trim(tp.cm_cdt1), length(trim(tp.cm_cdt1)))        as basestyle_id,
    max_by(trim(tp.generic_id), length(trim(tp.generic_id)))  as generic_id,
    max(tp.vendor_id)                                         as vendor_id,
    max(tp.customer)                                          as customer,
    max(tp.new_repeat)                                        as new_repeat,
    max(tp.initial_ticket_price)                              as initial_ticket_price,
    max(tp.extended_size_name)                                as extended_size_name,
    -- Markdown dates rolled up from material grain via t_pricing join
    min(pr.first_md_date_direct)                              as first_md_date_direct,
    max(pr.last_md_date_direct)                               as last_md_date_direct,
    min(pr.first_md_date_retail)                              as first_md_date_retail,
    max(pr.last_md_date_retail)                               as last_md_date_retail
from {{ ref('stg_edw__t_product') }} tp
left join pricing_md_by_material pr
    on tp.material_id = pr.material_id
where tp.season_year >= year(current_date) - 4
  and tp.season_year is not null
  and tp.cm_cdt1 is not null
  and trim(tp.cm_cdt1) <> ''
  and tp.generic_id is not null
  and trim(tp.generic_id) <> ''
  and tp.material_category <> '11'
  and tp.color_code <> 'NC9999'
group by
    {{ normalize_base_style_id('tp.cm_cdt1') }},
    {{ normalize_base_style_id('tp.generic_id') }},
    tp.color_code
