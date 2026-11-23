-- Madewell product attributes and product hash key (product hash in Adhoc_Transaction_MW.sql: parent product id
-- without GA4 style fallback). Grain: one row per CDP product id.
with products as (

    select * from {{ ref('stg_cdp_mw__productsummary') }}

),

primary_category as (

    select * from {{ ref('int_product_categories_mw__ranked_primary') }}

)

select
    'cdp' as product_source,
    p.id as source_id,
    p.parentproductid as parent_product_id,
    p.c_construction as construction,
    p.c_label as label,
    iff(p.c_marketplaceflag = 'T', 'Yes', 'No') as marketplace_flag,
    p.c_merchfit as merchandise_fit,
    p.c_occasion as occasion,
    p.c_pattern as pattern,
    p.c_priceposition as price_position,
    'Madewell' as brand,
    p.description as product_style,
    p.c_sustainability as sustainability,
    p.color as color_id,
    p.imageurl as style_image,
    pc.level1name,
    pc.level2name,
    pc.level3name,
    pc.level4name,
    pc.level5name,
    {{ product_hash_key('p', 'pc', 'p.parentproductid') }} as product_hash
from products as p
left join primary_category as pc
    on pc.productid = p.id
