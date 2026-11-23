-- Fetching ecomm traffic from Universal Analytics (UA) int model for JC

WITH 
traffic_jc_ua AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        updated_at
    FROM {{ ref('int_ga360__aggregate_ua_ecom_traffic_jc') }}
),

-- Fetching ecomm traffic from Universal Analytics (UA) int model for FA
 
traffic_fa_ua AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        updated_at
    FROM {{ ref('int_ga360__aggregate_ua_ecom_traffic_fa') }}
),


-- Fetching ecomm traffic from Universal Analytics (UA) int model for MW
 
traffic_mw_ua AS(
    SELECT 
        traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        traffic_count,
        updated_at
    FROM {{ ref('int_ga360__aggregate_ua_ecom_traffic_mw') }}
),

final AS(
    SELECT * FROM traffic_jc_ua
    UNION ALL
    SELECT * FROM traffic_fa_ua
    UNION ALL
    SELECT * FROM traffic_mw_ua

)

SELECT * FROM final