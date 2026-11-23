-- GA4 material id -> marketing product hash (CTE dim_item in GA4.sql). Grain: one row per material_id.
with items as (

    select distinct material_id from {{ ref('stg_ga4__dim_item_jc') }}

)

select
    i.material_id,
    p.product_hash
from items as i
left join {{ ref('int_product_attributes_jc__unioned') }} as p
    on p.source_id = i.material_id
