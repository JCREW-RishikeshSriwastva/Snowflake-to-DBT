-- J.Crew / Factory product attributes and product hash key (Product.sql, the product hash in Adhoc_Transaction.sql
-- and GA4.sql). One input for dim_marketing_product, fct_transaction__jc and the GA4 facts, so keys always align.
-- Grain: one row per source id (CDP product id, or GA4 material id for items not in CDP).
with products as (

    select * from {{ ref('stg_cdp_jc__productsummary') }}

),

xref as (

    select * from {{ ref('stg_cdp_jc__productcategoryxref') }}

),

categories as (

    select * from {{ ref('stg_cdp_jc__productcategorysummary') }}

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

),

ga_items as (

    -- GA4 style fallback, filtered to materials that contain their style id (design D15: always filtered).
    select
        material_id,
        min(style_id) as style_id,
        boolor_agg(coalesce(is_missing_in_cdp, false)) as is_missing_in_cdp
    from {{ ref('stg_ga4__dim_item_jc') }}
    where material_id like '%' || style_id || '%'
    group by material_id

),

cdp_products as (

    select
        'cdp' as product_source,
        p.id as source_id,
        coalesce(p.parentproductid, g.style_id) as parent_product_id,
        p.c_construction as construction,
        p.c_label as label,
        iff(p.c_marketplaceflag = 'T', 'Yes', 'No') as marketplace_flag,
        p.c_merchfit as merchandise_fit,
        p.c_occasion as occasion,
        p.c_pattern as pattern,
        p.c_priceposition as price_position,
        case p.brandname when 'JCREW' then 'J.Crew' when 'FACTORY' then 'Factory' end as brand,
        p.description as product_style,
        p.c_sustainability as sustainability,
        p.color as color_id,
        p.imageurl as style_image,
        pc.level1name,
        pc.level2name,
        pc.level3name,
        pc.level4name,
        pc.level5name,
        {{ product_hash_key('p', 'pc', 'coalesce(p.parentproductid, g.style_id)') }} as product_hash
    from products as p
    left join ga_items as g
        on g.material_id = p.id
    left join primary_category as pc
        on pc.productid = p.id

),

ga_only_items as (

    -- As in USP_POPULATE_ADHOC_PRODUCT: only GA4 items flagged is_missing_in_cdp = TRUE are added. GA4 items that are
    -- absent from CDP but not flagged get no product row, so a few GA4 fact keys may not resolve (same as legacy).
    select
        'ga4' as product_source,
        g.material_id as source_id,
        g.style_id as parent_product_id,
        null as construction,
        null as label,
        'No' as marketplace_flag,
        null as merchandise_fit,
        null as occasion,
        null as pattern,
        null as price_position,
        null as brand,
        null as product_style,
        null as sustainability,
        null as color_id,
        null as style_image,
        null as level1name,
        null as level2name,
        null as level3name,
        null as level4name,
        null as level5name,
        {{ legacy_hash_key(['g.style_id', "''", "''", "'No'", "''", "''", "''", "''", "''", "''", "''", "''", "''", "''", "''", "''", "''", "''"], trailing='') }} as product_hash
    from ga_items as g
    where g.is_missing_in_cdp
      and not exists (select 1 from products as p where p.id = g.material_id)

)

select * from cdp_products
union all
select * from ga_only_items
