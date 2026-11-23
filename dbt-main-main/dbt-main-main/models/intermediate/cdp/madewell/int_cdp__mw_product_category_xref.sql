{{
    config(
        materialized='table',
        unique_key='product_category_xref_id'
    )
}}
WITH
product AS (
    SELECT * FROM {{ ref('int_cdp__mw_product') }}
),

product_category AS (
    SELECT * FROM {{ ref('int_cdp__mw_product_category') }}
),

prekey AS (
    SELECT
        p.product_id,
        p.last_updated_datetime,
        COALESCE(pc.product_category_id, p.product_category_id) AS product_category_id
    FROM
        product AS p
    LEFT JOIN
        product_category AS pc
        ON p.product_category_id = pc.product_category_id
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['product_id']) }} AS product_category_xref_id,
    *
FROM
    prekey
