{{ config(
    materialized='view'
) }}

/*
    MART VIEW: Prepack-Component Bridge

    Purpose: Expose prepack → component relationships for analytics consumers.
    Source: int_product__explode_prepack_components (MAST + STPO)
    Replaces: EDW.ANALYTICS.T_PRODUCT_PREPACK

    Grain: One row per prepack_material_id + component_material_id
*/

SELECT
    prepack_material_id,
    bill_of_material_id,
    component_material_id,
    component_quantity,
    component_base_uom,
    prepack_total_quantity
FROM {{ ref('int_product__explode_prepack_components') }}
