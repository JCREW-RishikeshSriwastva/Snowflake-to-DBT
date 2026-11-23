{{
    config(
        materialized = 'incremental',
        unique_key='pk',
        incremental_strategy='merge',
        on_schema_change= 'sync_all_columns',
    )
}}

WITH source AS (
    SELECT * FROM {{ source('edw', 't_forecast_rev_day') }}
),

renamed AS (
    SELECT
        distr_chan AS distribution_channel,
        zversion AS version,
        zeffefpo AS day_break,
        CAST(calday AS int) AS forecast_date --pk gets created with integer date and dist_chan on all tables unioned upstream
    FROM source
)
,

final AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['forecast_date','distribution_channel']) }} AS pk,
        TO_DATE(TO_CHAR(forecast_date), 'YYYYMMDD') as forecast_date,
        distribution_channel,
        version,
        day_break,
        CURRENT_TIMESTAMP() AS updated_at
    FROM renamed
{% if is_incremental() %}
    WHERE updated_at > (SELECT MAX(updated_at) AS max_update FROM {{ this }})
{% endif %}
)

SELECT * FROM final
