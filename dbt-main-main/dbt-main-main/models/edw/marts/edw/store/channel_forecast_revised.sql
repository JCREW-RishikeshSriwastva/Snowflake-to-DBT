{{
    config(
        materialized = 'incremental',
        unique_key= 'pk',
        incremental_strategy= 'merge',
        on_schema_change= 'sync_all_columns',
        sort = 'forecast_date',
      
    )
}}

WITH mw AS (
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM {{ ref('stg_sharepoint__channel_forecast_revised_mw') }}

),

fa AS (

    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM {{ ref('stg_sharepoint__channel_forecast_revised_fa') }}

),

jc AS (
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM {{ ref('stg_sharepoint__channel_forecast_revised_jc') }}
),

legacy AS (
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM {{ ref('stg_edw__t_forecast_rev_day') }}
),

combined AS (
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM mw
    UNION
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM fa
    UNION
    SELECT
        pk,
        forecast_date,
        distribution_channel,
        version,
        day_break
    FROM jc

) 

{% if not is_incremental() %}
/* only on the first run:
    Filter legacy to:
  only grab records where there's a legacy pk, no matching sharepoint file pk
*/
    , non_overlapped_historical AS (
        SELECT 
            legacy.*
        FROM combined new 
        FULL OUTER JOIN legacy
            ON new.pk = legacy.pk
        WHERE 
            legacy.pk IS NOT NULL
            AND new.pk IS NULL 

    )
{% endif %}   

, final_combined AS (
SELECT
    pk,
    forecast_date,
    distribution_channel,
    version,
    day_break,
    CURRENT_TIMESTAMP() AS updated_at
FROM combined
    {% if not is_incremental() %}
        UNION
        SELECT 
            pk,
            forecast_date,
            distribution_channel,
            version,
            day_break,
            CURRENT_TIMESTAMP() AS updated_at
        FROM non_overlapped_historical
    {% endif %}

)

select * from final_combined
