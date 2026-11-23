{{ config(
    materialized='view'
) }}

SELECT {{ dbt_utils.star(from=ref('int_purchase_order__prepare_open_orders'), except=['is_prepack_parent']) }}
FROM {{ ref('int_purchase_order__prepare_open_orders') }}
WHERE is_prepack_parent = FALSE
