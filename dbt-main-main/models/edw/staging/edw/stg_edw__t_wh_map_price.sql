WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('edw', 't_wh_map_price')) }}
    FROM {{ source('edw', 't_wh_map_price') }}

)

/*
  Legacy BW staging for dim_wholesale_material_cost hybrid cutover and ctrl audits.

  Intentionally NO wholesale_plants() filter — keep all plants from T_WH_MAP_PRICE so
  the initial build can seed the widest legacy key set. Wholesale plant scoping for go-forward
  SAP rows lives only on the MBEW path in dim_wholesale_material_cost (incremental winning).
*/
SELECT
    COALESCE(material, '') AS material_id,
    COALESCE(plant, '') AS store_number,
    ROUND(COALESCE(zunt_cst, 0), 2) AS unit_cost,
    CAST(COALESCE(price_unit, 0) AS NUMBER(18, 0)) AS price_unit,
    COALESCE(currency, 'USD') AS local_currency,
    CASE
        WHEN NULLIF(TRIM(rspl_tstmp), '') IN ('0', '00000000000000')
            THEN NULL
        ELSE TRY_TO_TIMESTAMP_NTZ(TRIM(rspl_tstmp), 'YYYYMMDDHH24MISS')
    END AS last_change_timestamp,
    update_ts AS updated_at
FROM source
