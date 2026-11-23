/*
    Control Report: Wholesale Material Cost (hybrid cutover)

    Purpose: Compare the expected SAP-preferred reconciliation
    (MBEW ∪ T_WH_MAP_PRICE, SAP wins on key collision) with dim_wholesale_material_cost.

    Primary key: material_id + store_number.

    a_query (old_wholesale_material_cost) mirrors the dim initial-build win logic:
      1. SAP MBEW — wholesale_plants(), blank BWTAR, not LVORM; dedupe CDC
      2. T_WH_MAP_PRICE — all plants (no wholesale filter); dedupe
      3. UNION ALL then QUALIFY prefer source_system = 'sap'

    b_query: dim_wholesale_material_cost as built.

    Expected after the initial dim build:
      - Very high in_a + in_b with matching unit_cost / price_unit
      - Small residuals: timing if MBEW moved between dim run and ctrl run,
        or dim still on incremental-only state without BW seed

    Operations:
      - The production T_WH_MAP_PRICE job is scoped to wholesale plants.
      - Run this control during stabilization to confirm SAP-winning incremental loads
        remain aligned; revisit targeted cleanup only if residuals trend upward.

    Excluded: updated_at, last_change_timestamp, local_currency, source_system.

    To get detailed rows: replace final with
      select * from all_records where in_a = false or in_b = false order by 1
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
    audit_helper.compare_queries(
        a_query     = old_wholesale_material_cost,
        b_query     = new_dim_wholesale_material_cost,
        primary_key = ['material_id', 'store_number'],
        summarize   = true
    )
}}
