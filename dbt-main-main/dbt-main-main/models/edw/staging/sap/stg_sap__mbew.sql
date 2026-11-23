WITH

source AS (

    SELECT * FROM {{ source('sap', 'mbew') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'bwkey','matnr', 'bwtar']) }} AS pk,
        mandt AS client_id,
        bwkey AS plant,
        matnr AS material_id,
        bwtar AS valuation_type,
        CAST(verpr AS number(18, 2)) AS unit_cost,
        CAST(peinh AS number(18, 0)) AS price_unit,
        CASE
            WHEN NULLIF(TRIM(timestamp), '') IN ('0', '00000000000000')
                THEN NULL
            ELSE TRY_TO_TIMESTAMP_NTZ(TRIM(timestamp), 'YYYYMMDDHH24MISS')
        END AS last_change_timestamp,
        gldelflag AS is_deleted,
        {{ general_indicator_flag('lvorm') }} AS valuation_deletion_indicator,
        glchangetime AS last_synced_at
    FROM source

)

SELECT * FROM renamed
