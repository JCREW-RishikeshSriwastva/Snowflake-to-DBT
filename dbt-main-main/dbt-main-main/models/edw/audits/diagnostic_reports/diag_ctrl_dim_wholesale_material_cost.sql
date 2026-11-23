{{
    config(
        materialized='view',
        enabled=false
    )
}}

/*
    Diagnostic companion to ctrl_dim_wholesale_material_cost.

    Usage in the dbt Cloud IDE:
      Preview as-is → Report 4: high-level summary (Matches / Mismatches / In old not new / Not in old in new)

      Swap the final SELECT to one of the lines below for other reports:

        select * from diag_per_pk
            Report 1 — one row per failing pk; status label + mismatch_detail object

        select * from diag_per_column
            Report 2 — one row per column; count_pk_mismatches and count_is_only_mismatch

        select * from diag_column_detail where column_name = '<col>'
            Report 3 — old_state_value vs. new_state_value for a specific column

    When diagnosing a production failure, enable dbt Cloud defer so that ref() resolves
    to production artifacts if upstream models have not been built in your dev schema.

    Operational note:
      The production T_WH_MAP_PRICE job is scoped to wholesale plants. After the initial
      hybrid seed, use this diagnostic during stabilization to investigate any growing
      key or attribute differences before introducing targeted cleanup.
*/

{% set old_wholesale_material_cost %}

WITH sap_current AS (

    SELECT
        material_id,
        plant AS store_number,
        unit_cost,
        price_unit,
        'sap' AS source_system
    FROM {{ ref('stg_sap__mbew') }}
    WHERE plant IN {{ wholesale_plants() }}
        AND COALESCE(valuation_type, '') = ''
        AND NOT COALESCE(valuation_deletion_indicator, FALSE)
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY material_id, plant
        ORDER BY
            last_change_timestamp DESC NULLS LAST,
            last_synced_at DESC NULLS LAST
    ) = 1

),

legacy_bw AS (

    SELECT
        material_id,
        store_number,
        unit_cost,
        price_unit,
        'bw' AS source_system
    FROM {{ ref('stg_edw__t_wh_map_price') }}
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY material_id, store_number
        ORDER BY
            last_change_timestamp DESC NULLS LAST,
            updated_at DESC NULLS LAST
    ) = 1

),

reconciled AS (

    SELECT
        material_id,
        store_number,
        unit_cost,
        price_unit,
        source_system
    FROM (
        SELECT * FROM sap_current
        UNION ALL
        SELECT * FROM legacy_bw
    )
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY material_id, store_number
        ORDER BY CASE WHEN source_system = 'sap' THEN 1 ELSE 2 END
    ) = 1

)

SELECT
    COALESCE(material_id, '') AS material_id,
    COALESCE(store_number, '') AS store_number,
    ROUND(COALESCE(unit_cost, 0), 2) AS unit_cost,
    ROUND(COALESCE(price_unit, 0), 0) AS price_unit
FROM reconciled

{% endset %}


{% set new_dim_wholesale_material_cost %}

SELECT
    COALESCE(material_id, '') AS material_id,
    COALESCE(store_number, '') AS store_number,
    ROUND(COALESCE(unit_cost, 0), 2) AS unit_cost,
    ROUND(COALESCE(price_unit, 0), 0) AS price_unit
FROM {{ ref('dim_wholesale_material_cost') }}

{% endset %}


{{
    ctrl_diagnostics(
        a_query     = old_wholesale_material_cost,
        b_query     = new_dim_wholesale_material_cost,
        primary_key = ['material_id', 'store_number'],
        columns     = [
            'unit_cost',
            'price_unit'
        ]
    )
}}
