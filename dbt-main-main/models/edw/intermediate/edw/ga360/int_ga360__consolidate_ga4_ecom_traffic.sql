-- Fetching ecomm traffic from GA4 staging model for JC

WITH traffic_jc_ga4 AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        updated_at
    FROM {{ ref('stg_ga360__ga4_prd_day_platform_sessions_jc') }}
    WHERE traffic_date >= '2024-02-04'
),


-- Fetching ecomm traffic from GA4 staging model for FA

traffic_fa_ga4 AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        updated_at
    FROM {{ ref('stg_ga360__ga4_prd_day_platform_sessions_fa') }}
    WHERE traffic_date >= '2024-02-04'
    
),

-- Fetching ecomm traffic from GA4 staging model for MW

traffic_mw_ga4 AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        updated_at
    FROM {{ ref('stg_ga360__ga4_prd_day_platform_sessions_mw') }}
    WHERE traffic_date >= '2024-02-04'
),

--Combining them all
final AS(
    SELECT * FROM traffic_jc_ga4
    UNION ALL
    SELECT * FROM traffic_fa_ga4
    UNION ALL
    SELECT * FROM traffic_mw_ga4

)

SELECT * FROM final order by traffic_pk