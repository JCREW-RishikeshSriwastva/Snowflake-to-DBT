-- Madewell product attributes and product hash key (product hash in Adhoc_Transaction_MW.sql: parent product id
-- without GA4 style fallback). Grain: one row per CDP product id.
with products as (

    select * from {{ ref('stg_cdp_mw__productsummary') }}

),

xref as (

    select * from {{ ref('stg_cdp_mw__productcategoryxref') }}

),

categories as (

    select * from {{ ref('stg_cdp_mw__productcategorysummary') }}

),

-- Legacy match: the procedures LEFT JOIN every category of a product (PRODUCTCATEGORYXREF is one-to-many), so a
-- product with several categories yields one row (and one hash) per category. Reproduced exactly.
primary_category as (

    select
        x.productid,
        c.id as productcategoryid,
        c.level1name,
        c.level2name,
        c.level3name,
        c.level4name,
        c.level5name
    from xref as x
    left join categories as c
        on c.id = x.productcategoryid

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
    -- Legacy: only products whose CDP brand name is MADEWELL get a brand; the ~2,800 with a NULL brand name stay blank.
    case when p.brandname = 'MADEWELL' then 'Madewell' end as brand,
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
