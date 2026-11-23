{{ config(
    materialized='view'
) }}

SELECT {{ dbt_utils.star(from=ref('int_purchase_order__prepare_goods_receipt'), except=['is_prepack_parent']) }}
FROM {{ ref('int_purchase_order__prepare_goods_receipt') }}
WHERE is_prepack_parent = FALSE
