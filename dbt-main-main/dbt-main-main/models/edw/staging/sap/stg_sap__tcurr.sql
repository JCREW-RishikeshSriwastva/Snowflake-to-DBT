WITH

source AS (
    SELECT * FROM {{ source('sap', 'tcurr_v') }}
),

grouped AS (
    SELECT
        kurst AS exchange_rate_type,
        TO_DATE(LEFT(99999999 - gdatu, 8), 'YYYYMMDD') AS exchange_rate_date,
        fcurr AS source_currency,
        tcurr AS target_currency,
        ukurs AS exchange_rate,
        glchangetime AS last_synced_at
    FROM source    
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['exchange_rate_type', 'exchange_rate_date', 'source_currency', 'target_currency']) }} AS pk,
        exchange_rate_type,
        exchange_rate_date,
        source_currency,
        target_currency,
        exchange_rate,
        last_synced_at
    FROM grouped
)


SELECT * FROM renamed
