-- Marketing product dimension (replaces USP_POPULATE_PRODUCT_ADHOC -> rpt."Product").
-- Grain: one row per product hash id. J.Crew/Factory (CDP_JC + GA4-only items) and Madewell rows are kept apart by
-- brand; the same hash expression feeds fct_transaction__{jc,mw} and the GA4 facts.
-- NOTE legacy difference: Madewell products were missing from the legacy table although fct_transaction__mw keys
-- reference them; they are added from CDP.PUBLIC.PRODUCTSUMMARY (design D13).
with products as (

    select * from {{ ref('int_product_attributes_jc__unioned') }}
    union all
    select * from {{ ref('int_product_attributes_mw__hashed') }}

)

select
    product_hash as id,
    parent_product_id,
    construction,
    label,
    marketplace_flag,
    merchandise_fit,
    occasion,
    pattern,
    price_position,
    brand,
    product_style,
    concat(parent_product_id, ' - ', product_style) as style_id_name,
    sustainability,
    color_id,
    style_image,
    level1name as level_1,
    level2name as level_2,
    level3name as level_3,
    level4name as level_4,
    level5name as level_5
from products
-- Every hashed attribute is an output column, so rows with the same hash are identical (legacy SELECT DISTINCT).
qualify row_number() over (partition by product_hash order by product_source, source_id) = 1
