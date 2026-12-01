-- GA4 material id -> marketing product hash, exactly as the dim_item CTE of USP_POPULATE_GA4 (fact GA4 / fact GA4 View
-- Cart): every DIM_ITEM_JC row, its own style_id as the parent-product fallback, every product category (LEFT JOINs).
-- Grain: one row per distinct material_id x product hash.
select distinct
    {{ product_hash_key('ps', 'pcs', 'coalesce(ps.parentproductid, ip.style_id)') }} as product_hash,
    ip.material_id
from {{ ref('stg_ga4__dim_item_jc') }} as ip
left join {{ ref('stg_cdp_jc__productsummary') }} as ps
    on ip.material_id = ps.id
left join {{ ref('stg_cdp_jc__productcategoryxref') }} as px
    on px.productid = ps.id
left join {{ ref('stg_cdp_jc__productcategorysummary') }} as pcs
    on pcs.id = px.productcategoryid
