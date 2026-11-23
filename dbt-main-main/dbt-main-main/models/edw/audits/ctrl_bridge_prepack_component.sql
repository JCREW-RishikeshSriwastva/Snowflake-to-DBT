{{
    config(
        materialized='view',
        enabled=true
    )
}}

/*
    Control Report: Prepack-Component Bridge

    Purpose: Compare legacy EDW.ANALYTICS.T_PRODUCT_PREPACK with new bridge_prepack_component.

    Grain / primary key:
      prepack_material_id + component_material_id

    Compared columns (overlap with intermediate/mart only):
      component_quantity, component_base_uom

    Excluded:
      bill_of_material_id — legacy table has ZSTLKN (item node), not STLNR (BOM number)
      prepack_total_quantity — derived in the new model (SUM of component_quantity)

    To get detailed rows that are not aligned, take the Snowflake query generated
    from this model and replace: select * from final
          with: select * from all_records where in_a = false or in_b = false order by 1
*/

{% set old_product_prepack %}

SELECT
    COALESCE(prepack_material_id, '') AS prepack_material_id,
    COALESCE(component_material_id, '') AS component_material_id,
    ROUND(COALESCE(component_quantity, 0), 2) AS component_quantity,
    COALESCE(component_base_uom, '') AS component_base_uom
FROM {{ ref('stg_edw__t_product_prepack') }}

{% endset %}


{% set new_bridge_prepack_component %}

SELECT
    COALESCE(prepack_material_id, '') AS prepack_material_id,
    COALESCE(component_material_id, '') AS component_material_id,
    ROUND(COALESCE(component_quantity, 0), 2) AS component_quantity,
    COALESCE(component_base_uom, '') AS component_base_uom
FROM {{ ref('bridge_prepack_component') }}

{% endset %}


{{
    audit_helper.compare_queries(
        a_query     = old_product_prepack,
        b_query     = new_bridge_prepack_component,
        primary_key = [
            'prepack_material_id',
            'component_material_id'
        ],
        summarize   = true
    )
}}
