-- CTE to bring Universal Analytics (UA) data for FY2023 for FA website
WITH
web_fa AS (

    {{ aggregate_web_data('stg_ga360__prd_day_country_sessions_fa') }} 

)

SELECT
    {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform']) }} AS traffic_pk,
    *
FROM web_fa