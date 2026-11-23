-- CTE to bring Universal Analytics (UA) data for FY2023 for JC website
WITH
web_jc AS (

    {{ aggregate_web_data('stg_ga360__prd_day_country_sessions_jc') }} 

),

-- CTE to bring Universal Analytics (UA) data for FY2023 for JC APP
app_jc AS (

    {{ aggregate_app_data('stg_ga360__prd_day_country_platform_jc') }}

)

SELECT
    {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform']) }} AS traffic_pk,
    *
FROM web_jc

UNION ALL

SELECT * FROM app_jc
