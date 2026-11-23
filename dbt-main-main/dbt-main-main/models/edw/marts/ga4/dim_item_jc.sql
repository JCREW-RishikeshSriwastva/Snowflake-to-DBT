WITH edw_source AS (
    SELECT

        material_id,
        price_point,
        silhouette,
        stretch,
        waist_size,
        occasion,
        web_occasion,
        body_length,
        construction,
        hem,
        neckline_rise,
        customer,
        detail,
        dignity,
        is_basic,
        fabric_specific,
        longevity,
        pattern,
        big_idea,
        direct_rollout_code,
        color_family,
        fashion_bucket

    FROM {{ ref('stg_edw__t_product') }}
),

cdp_prod AS(
    SELECT
        product_id,
        extended_size,
        color_description as color_name,
        description as style_id_name,
        product_url as style_image,
        image_url as style_color_image

    FROM {{ ref('product_summary__jc') }}
),

cdp_prod_cat_ref AS(
    SELECT
        product_id,
        product_category_id
    
    FROM {{ ref('product_category_xref__jc') }}
),

cdp_prod_cat AS(
    SELECT
        product_category_id,
        
        division_code,
        division_name,

        line_code,
        line_name,

        department_code,
        department_name,

        class_code,
        class_name,

        subclass_code,
        subclass_name
    
    FROM {{ ref('product_category_summary__jc') }}
),

cdp_consolidated_source AS(
    SELECT 
        cdp_prod_cat_ref.product_id,
        cdp_prod_cat.*,
        cdp_prod.style_image,
        cdp_prod.style_color_image,
        cdp_prod.extended_size,
        cdp_prod.color_name,
        cdp_prod.style_id_name
    FROM 
        cdp_prod_cat
    LEFT JOIN
        cdp_prod_cat_ref
    ON  cdp_prod_cat.product_category_id = cdp_prod_cat_ref.product_category_id
    LEFT JOIN
        cdp_prod
    ON  cdp_prod.product_id = cdp_prod_cat_ref.product_id

),

ga_source AS(
    SELECT
        variant_code,
        style_id,
            /* 
                    case when variant_code is not null then variant_code -- directly populate
                        when variant_code is null and style_id like '999999%' then style_id --if variant code is null and it's a zservice
                    else null END AS material_id,
            (variant_code IS NULL AND style_id not like '99999%') as is_style_row, --if variant code is null and not a zservice, item is from an event row without size/color context hence no variant_code key
            */
        COALESCE(variant_code, style_id, NULL) as material_id,
        (variant_code is NULL and style_id not like '999999%') as is_style_row, --we don't want zservice to be counted as style row
        color_id,
        --MAX(color_name) AS color_name,
        --MAX(size_name) AS size_name

    FROM {{ ref('int_ga4__unpack_item_events_jc') }}
    GROUP BY ALL
),

consolidated as (

SELECT
    --ga
    g.material_id,
    g.is_style_row,
    g.style_id,
    g.color_id,
    --g.color_name,
    --g.size_name,

    --cdp
    concat(coalesce(g.style_id, 'unknown'), coalesce(g.color_id, 'unknown')) as style_color_id,
    c.color_name,
    c.style_id_name,
    c.division_code,
    c.division_name,
    c.line_code,
    c.line_name,
    c.department_code,
    c.department_name,
    c.class_code,
    c.class_name,
    c.subclass_code,
    c.subclass_name,
    c.style_image,
    c.style_color_image,
    c.extended_size,

    --edw
    e.price_point,
    e.silhouette,
    e.stretch,
    e.waist_size,
    e.occasion,
    e.web_occasion,
    e.body_length,
    e.construction,
    e.hem,
    e.neckline_rise,
    e.customer,
    e.detail,
    e.dignity,
    e.is_basic,
    e.fabric_specific,
    e.longevity,
    e.pattern,
    e.big_idea,
    e.direct_rollout_code,
    e.color_family,
    e.fashion_bucket,

    CASE WHEN e.material_id IS NULL THEN TRUE ELSE FALSE END AS is_missing_in_edw,
    CASE WHEN c.product_id IS NULL THEN TRUE ELSE FALSE END AS is_missing_in_cdp,
    CURRENT_TIMESTAMP as updated_at  

FROM ga_source g
    /*
        Using ltrim in joins instead of select clause to avoid losing original formatting of respective source systems.
        Also defining (and excluding later) an additional column like material_id_clean.
    */
LEFT JOIN edw_source e
    ON ltrim(e.material_id, '0') = ltrim(g.material_id, '0')
LEFT JOIN cdp_consolidated_source c
    ON ltrim(c.product_id, '0') = ltrim(g.material_id, '0')
)

SELECT * FROM consolidated