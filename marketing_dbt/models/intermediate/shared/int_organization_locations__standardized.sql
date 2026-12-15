{{ config(materialized='ephemeral') }}

select distinct
    store_number,
    brand,
    region,
    sub_region,
    district,
    store_opened_date,
    store_comp_indicator,
    store_closed_date,
    store_opened_year as store_opened_fy,
    case store_concept when 'VALUE CENTER' then 'Value Center' when 'OUTLET' then 'Outlet' else '' end as store_concept
from {{ ref('stg_edw_reference__location') }}
where store_number not in (
    {%- for s in var('excluded_location_store_numbers') %}'{{ s }}'{% if not loop.last %}, {% endif %}{% endfor -%}
  )
  and store_number is not null
