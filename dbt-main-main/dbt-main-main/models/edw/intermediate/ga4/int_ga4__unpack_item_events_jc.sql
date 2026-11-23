{{
    config(
        materialized = "incremental",
        incremental_strategy = "delete+insert",
        unique_key = "event_date",
        cluster_by = 'event_date',
        on_schema_change = 'sync_all_columns'
    )
}}

{{ 
    choose_warehouse(incremental_wh='DBT_L_WH', full_load_wh='DBT_XL_WH', timeout = 28800) 
}}

WITH item_events as (
    SELECT
        event_key,
        session_key,
        event_name,
        event_date,
        is_app,
        is_add_to_cart,
        is_pdp_view,
        is_add_to_favorite,
        is_purchase,
        transaction_id,
        items
    FROM {{ ref('stg_ga4__analytics_jc')}}
    WHERE items is not null --don't need rows where there is no item
    {{ ga4_ci_lookback('event_date') }}
    {% if is_incremental() %}
        AND event_date >= CURRENT_DATE - INTERVAL '6 DAY'
    {% endif %}
    
),
--unpack first item array
unpack_item AS (
    SELECT
        t.*,
        NULLIF(f.value:affiliation::string,'(not set)')         AS affiliation,
        NULLIF(f.value:coupon::string, '(not set)')             AS coupon,
        NULLIF(f.value:creative_name::string, '(not set)')      AS creative_name,
        NULLIF(f.value:creative_slot::string, '(not set)')      AS creative_slot,
        NULLIF(f.value:item_id::string, '(not set)')            AS style_id,
        NULLIF(f.value:item_category::string, '(not set)')      AS item_category,
        NULLIF(f.value:item_category2::string, '(not set)')     AS item_category2,
        NULLIF(f.value:item_category3::string, '(not set)')     AS item_category3,
        NULLIF(f.value:item_category4::string, '(not set)')     AS item_category4,
        NULLIF(f.value:item_category5::string, '(not set)')     AS item_category5,
        f.index as item_index,
        f.value:item_params item_params -- to be flattened in next CTE
    FROM item_events t,
    LATERAL FLATTEN(input => t.items) f
),
--unpack second item array
unpack_item_params AS (
    SELECT
        t.* EXCLUDE (items, item_params), --don't need the unflattened fields anymore
        MAX(CASE WHEN f.value:key = 'variant_code' THEN NULLIF(f.value:value.string_value::string, '') END) AS variant_code,
        MAX(CASE WHEN f.value:key = 'size' THEN NULLIF(f.value:value.string_value::string,'') END)         AS size_name,
        MAX(CASE WHEN f.value:key = 'color_code' THEN NULLIF(f.value:value.string_value::string,'') END)   AS color_id,
        MAX(CASE WHEN f.value:key = 'color_name' THEN NULLIF(f.value:value.string_value::string,'') END)   AS color_name
    FROM unpack_item t,
    LATERAL FLATTEN(input => t.item_params) f
    GROUP BY ALL
),

cdp_prod AS(
    SELECT
     upc_code,
     max(product_id) product_id, --rare cases of more than one rows(style & product_id) of material both linked to upc code in CDP 
     max(parent_product_id) parent_product_id, --get parent_product_id which should be the style_id (when NULL, product_id IS the style_id)
     max(color) color --get color from CDP to enrich missing color_id
    FROM {{ ref('product_summary__jc') }}
    WHERE upc_code IS NOT NULL
    GROUP BY upc_code 
),

--if style_id from ga matches with upc in cdp then use CDP's product_id for variant_code which is true material
--also normalize style_id to avoid duplicates and enrich color_id when missing
clean_style_id AS (
    SELECT
        u.* EXCLUDE (variant_code, style_id, color_id),
        COALESCE(c.product_id, u.variant_code) AS variant_code, -- prioritize CDP material when style_id is a UPC
        COALESCE(c.parent_product_id, c.product_id, u.style_id) AS style_id, -- normalize style_id: use parent_product_id when available, if NULL then product_id IS the style_id, otherwise keep original
        COALESCE(c.color, u.color_id) AS color_id -- prioritize CDP color when available (consistent with dim_item_jc using CDP color_name), fallback to GA4
    FROM unpack_item_params u
    LEFT JOIN cdp_prod c ON u.style_id = c.upc_code
),

create_item_key AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'event_key',
            'variant_code',
            'style_id'        
        ]) }} as item_key,
        *
    FROM clean_style_id
    WHERE style_id is not null --to eliminate style_id = (notset)
    AND length(style_id) < 24  --eliminate long & invalid style_IDs like - 8B7B5751-A4BD-4DD6-9B73-185CD083BB61
    --drop select_item events where GA4 style_id/color_id don't match the SKU encoding (GA4 item_params glitch)
    AND (
        event_name <> 'select_item'
        OR (
            variant_code IS NULL
            OR (
                (style_id IS NULL OR SUBSTR(variant_code, 1, 5) = style_id)
                AND (color_id  IS NULL OR SUBSTR(variant_code, 6, 6) = color_id)
            )
        )
    )
),

dedup_item_key AS (
    SELECT
        *
    FROM create_item_key
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY item_key 
        ORDER BY coupon NULLS LAST --only rare instances of duplicate item_key is when either of them has null coupon.
    ) = 1
)

select * exclude (item_index) from dedup_item_key
