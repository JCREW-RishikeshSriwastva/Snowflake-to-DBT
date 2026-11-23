-- One primary category per product (PRODUCTCATEGORYXREF is one-to-many).
-- NOTE legacy difference: the procedures joined every category of a product, which duplicated
-- transaction / GA4 rows (and measures) once per category. The category with the most populated levels
-- wins, ties -> lowest PRODUCTCATEGORYID (design D14). Grain: one row per productid.
with xref as (

    select * from {{ ref('stg_cdp_mw__productcategoryxref') }}

),

categories as (

    select * from {{ ref('stg_cdp_mw__productcategorysummary') }}

)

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
