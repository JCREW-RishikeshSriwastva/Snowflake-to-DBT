{{
    config(
        materialized = 'view'
    )
}}

select
    material_id,
    generic_id,
    color_code,
    current_timestamp as updated_at
from {{ ref('dim_product') }}
where season_year >= year(current_date) - 4
  and season_year is not null
  and material_category <> '11'
  and color_code <> 'NC9999'