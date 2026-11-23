{{
    config(
        materialized='incremental',
        unique_key=['material_id', 'store_number'],
        incremental_strategy='merge',
        on_schema_change='sync_all_columns',
        tags=['wholesale', 'dim', 'scd1']
    )
}}

/*
  Wholesale material cost dimension (Type 1 SCD).
  Replaces EDW.ANALYTICS.T_WH_MAP_PRICE for wholesale MAP / unit cost reporting.

  =============================================================================
  HISTORY RECONCILIATION (SAP_ECC MBEW vs T_WH_MAP_PRICE) - SAP wins on key collision
  =============================================================================
  Type 1 SCD: one row per (material_id, store_number); attributes overwrite in place;
  no valid_from / valid_to.

  Initial build (before the incremental relation exists):
    1. Current SAP MBEW via stg_sap__mbew — scoped to wholesale_plants(), blank BWTAR,
       not LVORM-deleted. source_system = 'sap'
    2. Legacy BW via stg_edw__t_wh_map_price — NO wholesale plant filter (all plants in
       T_WH_MAP_PRICE) so cutover retains the widest legacy key coverage.
       source_system = 'bw'
    3. UNION ALL, then QUALIFY: prefer SAP on key collision (current wins over history)

  Incremental (daily):
    - SAP MBEW only (wholesale plant filter + watermark on last_change_timestamp /
      last_synced_at). Merge Type 1 on (material_id, store_number).
    - T_Table is NOT re-read — prevents resurfacing BW-only noise and keeps SAP as
      the winning go-forward source ("incremental winning").
    - The production T_WH_MAP_PRICE job is already scoped to wholesale plants.
      After the initial hybrid seed, monitor incremental results and controls for an
      agreed stabilization period.

  Deletion handling:
    - Exclude SAP LVORM via valuation_deletion_indicator.
    - Do NOT filter is_deleted = 'D' (gldelflag): CDC-flagged zero-TIMESTAMP active rows.
    - Incremental merge does not physically remove keys already persisted in the dim.
      Monitor LVORM/deleted-key behavior and add targeted delete handling if controls
      show it is needed.

  Currency: sourced from the store model by store number.

  Related: store, stg_edw__t_wh_map_price (legacy seed + ctrl), wholesale_plants() macro.
*/

WITH stores AS (

    SELECT
        store_number,
        store_currency
    FROM {{ ref('store') }}

),

mbew AS (

    SELECT
        material_id,
        plant AS store_number,
        unit_cost,
        price_unit,
        last_change_timestamp,
        last_synced_at,
        'sap' AS source_system
    FROM {{ ref('stg_sap__mbew') }}
    WHERE plant IN {{ wholesale_plants() }}
        AND COALESCE(valuation_type, '') = ''
        AND NOT COALESCE(valuation_deletion_indicator, FALSE)
    {% if is_incremental() %}
        AND (
            last_change_timestamp > COALESCE(
                (SELECT MAX(last_change_timestamp) FROM {{ this }} WHERE source_system = 'sap'),
                '1900-01-01'::timestamp_ntz
            )
            OR last_synced_at > COALESCE(
                (SELECT MAX(last_synced_at) FROM {{ this }} WHERE source_system = 'sap'),
                0
            )
        )
    {% endif %}

),

sap_current AS (

    SELECT
        mbew.material_id,
        mbew.store_number,
        mbew.unit_cost,
        mbew.price_unit,
        stores.store_currency AS local_currency,
        mbew.last_change_timestamp,
        mbew.last_synced_at,
        mbew.source_system
    FROM mbew
    LEFT JOIN stores
        ON mbew.store_number = stores.store_number
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY mbew.material_id, mbew.store_number
        ORDER BY
            mbew.last_change_timestamp DESC NULLS LAST,
            mbew.last_synced_at DESC NULLS LAST
    ) = 1

),

{% if not is_incremental() %}
/*
  Legacy seed — initial build only.
  No wholesale_plants() filter: keep all T_WH_MAP_PRICE plants for maximum cutover
  coverage; SAP still wins on overlapping keys.
*/
legacy_bw AS (

    SELECT
        material_id,
        store_number,
        unit_cost,
        price_unit,
        COALESCE(local_currency, 'USD') AS local_currency,
        last_change_timestamp,
        CAST(NULL AS NUMBER) AS last_synced_at,
        'bw' AS source_system
    FROM {{ ref('stg_edw__t_wh_map_price') }}
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY material_id, store_number
        ORDER BY
            last_change_timestamp DESC NULLS LAST,
            updated_at DESC NULLS LAST
    ) = 1

),
{% endif %}

unioned AS (

    SELECT * FROM sap_current

    {% if not is_incremental() %}
    UNION ALL
    SELECT * FROM legacy_bw
    {% endif %}

),

reconciled AS (

    SELECT
        material_id,
        store_number,
        unit_cost,
        price_unit,
        local_currency,
        last_change_timestamp,
        last_synced_at,
        source_system
    FROM unioned
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY material_id, store_number
        ORDER BY
            CASE WHEN source_system = 'sap' THEN 1 ELSE 2 END,
            last_change_timestamp DESC NULLS LAST,
            last_synced_at DESC NULLS LAST
    ) = 1

)

SELECT
    material_id,
    store_number,
    unit_cost,
    CAST(price_unit AS NUMBER(18, 0)) AS price_unit,
    local_currency,
    last_change_timestamp,
    last_synced_at,
    source_system,
    CURRENT_TIMESTAMP() AS updated_at
FROM reconciled
