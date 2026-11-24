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

-- One primary category per product (PRODUCTCATEGORYXREF is one-to-many).
-- NOTE legacy difference: the procedures joined every category of a product, which duplicated
-- transaction / GA4 rows (and measures) once per category. The category with the most populated levels
-- wins, ties -> lowest PRODUCTCATEGORYID (design D14). Grain: one row per productid.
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
    inner join categories as c
        on c.id = x.productcategoryid
    qualify row_number() over (
        partition by x.productid
        order by
            iff(c.level5name is not null, 1, 0) + iff(c.level4name is not null, 1, 0) + iff(c.level3name is not null, 1, 0)
                + iff(c.level2name is not null, 1, 0) + iff(c.level1name is not null, 1, 0) desc,
            c.id
    ) = 1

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
