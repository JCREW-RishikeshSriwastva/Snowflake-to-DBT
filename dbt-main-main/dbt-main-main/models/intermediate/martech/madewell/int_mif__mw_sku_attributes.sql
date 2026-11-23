{{
    config(
        materialized='table',
        unique_key='ID'
    )
}}

WITH
stg_sfcc_mw_product AS (
    SELECT
        ID,
        ITEM_GROUP_ID
    FROM {{ ref('stg_sfcc__mw_product') }}
    WHERE ID LIKE '99%' AND LENGTH(ID) = 11
),

stg_mif_mw_sku AS (
    SELECT
        js.style,
        js.ean_upc,
        js.ean_upc as sku_id,
        js.color_cd,
        js.color_family_desc,
        TRIM (REPLACE (js.color_name, js.color_cd, '')) AS color_name,
        js.size_cd,
        js.size_desc,
        js.variant,
        js.gtin
    FROM {{ ref('stg_mif__mw_sku') }} js
    where js.web_active_flag = 1
),

stg_mif_mw_active_product AS (
    select
        s.ean_upc as sku_code,
        'A' as prd_status_cd,
        'A' as sku_status_cd,
        '/Products/' || p.MERCHANT_HIER_DIV_CD || '/' || p.MERCHANT_HIER_LINE_CD || '/' || p.MERCHANT_HIER_DEPT_CD || '/' || p.MERCHANT_HIER_CLASS_CD || '/' || p.MERCHANT_HIER_CAT_CD || '/' || s.STYLE || '/' ||s.ean_upc as path,
        s.ean_upc as prd_id
    from
        {{ ref('stg_mif__mw_product') }} p,
        {{ ref('stg_mif__mw_sku') }} s
    WHERE (1 = 1) and p.style=s.style
    and s.web_active_flag = 1
),

stg_mif_inv AS (
    select  
        i.product,
        i.sku
    from
        {{ ref('stg_mif__mw_web_inv') }} i
    order by i.product, DECODE(i.sellable_oh_qty, NULL,0,  i.sellable_oh_qty) desc, DECODE(i.sellable_oh_rtl, NULL,0,  i.sellable_oh_rtl) desc  
),

int_sku_attributes AS (
    select
        B.ean_upc AS sku,
        B.style,
        B.sku_id,
        B.color_cd,
        B.color_name,
        B.size_cd,
        B.size_desc,
        B.variant,
        B.color_family_desc,
        B.gtin AS gtin_sku,
        case 
            when D.id is not null then 'A'
            else 'I'
        end as sku_status,
        A.path,
        A.prd_id
    from stg_mif_mw_active_product A
    inner join stg_mif_mw_sku B ON A.sku_code=B.ean_upc
    left join stg_mif_inv C ON A.sku_code=C.sku
    left join stg_sfcc_mw_product D on A.sku_code=D.id
)

select * from int_sku_attributes
