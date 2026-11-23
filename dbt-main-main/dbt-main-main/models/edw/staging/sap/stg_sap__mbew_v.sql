WITH source AS (
    SELECT
        {{ dbt_utils.star(from=source('sap', 'mbew_v')) }}
    FROM {{ source('sap', 'mbew_v') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt','matnr', 'bwkey', 'bwtar']) }} as pk,
        mandt AS client_id,
        matnr as material_id,
        bwkey as store_number,
        bwtar as valuation_type,
        TRY_CAST(lfgja as INTEGER) as fiscal_year,
        TRY_CAST(lfmon as INTEGER) as fiscal_period,
        CAST(verpr as number(18,2)) AS unit_cost, -- number
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)
SELECT * FROM renamed