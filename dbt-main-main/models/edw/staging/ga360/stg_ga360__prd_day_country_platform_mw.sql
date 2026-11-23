WITH 

source AS (
    SELECT
        {{ dbt_utils.star(from=source('src_ga360_mw', 'prd_day_country_platform')) }}
    FROM {{ source('src_ga360_mw', 'prd_day_country_platform') }}
),


renamed AS (

    SELECT
        UPPER(org_id) AS brand,
        TO_DATE(DAY,'YYYYMMDD') AS traffic_date,
        platform AS traffic_platform,
        country AS traffic_country,
        TRY_CAST(sessions AS integer) AS traffic_count,
        record_created_date AS updated_at
    
    FROM source
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform','traffic_country','updated_at']) }} AS traffic_pk,
    *
FROM renamed
