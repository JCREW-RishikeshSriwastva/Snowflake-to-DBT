WITH 

source AS (
    SELECT
        {{ dbt_utils.star(from=source('src_ga360_fa', 'ga4_prd_day_platform_sessions')) }}
    FROM {{ source('src_ga360_fa', 'ga4_prd_day_platform_sessions') }}
),

renamed AS (
    SELECT 
        UPPER(org_id) AS brand,
        TO_DATE(date,'YYYYMMDD') AS traffic_date,
        CASE
            WHEN LOWER(platform) = 'web' THEN 'Web'
            ELSE platform
        END AS traffic_platform,
        TRY_CAST(sessions AS integer) AS traffic_count,
        record_created_date as updated_at
    FROM source

)

SELECT
    {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform']) }} AS traffic_pk,
    *
FROM renamed
