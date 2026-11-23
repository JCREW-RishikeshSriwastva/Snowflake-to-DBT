{{
    config(
        materialized = 'incremental',
        unique_key= 'pk',
        incremental_strategy= 'merge',
        on_schema_change= 'sync_all_columns',
        full_refresh = False
    )
}}

WITH source AS (
    SELECT * FROM {{ source('src_sharepoint_pbi', 'channel_forecast_revised_mw') }}
),

renamed AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['date', 'DISTRIBUTION_CHANNEL']) }} AS pk,
        date AS forecast_date,
        distribution_channel,
        version,
        day_break,
        CURRENT_TIMESTAMP AS updated_at
    FROM source
),

final AS (
    SELECT
        pk,
        TO_DATE(TO_CHAR(forecast_date), 'YYYYMMDD') as forecast_date,
        distribution_channel,
        version,
        day_break,
        updated_at
    FROM renamed
    {% if is_incremental() %}
        WHERE renamed.updated_at > (SELECT MAX(updated_at) FROM {{ this }} )
    {% endif %}
)

SELECT * FROM final
