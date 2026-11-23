-- CTE to bring Universal Analytics (UA) data for FY2023 for MW website
WITH
web_mw AS (

    {{ aggregate_web_data('stg_ga360__prd_day_country_sessions_mw') }}

),

-- CTE to bring Universal Analytics (UA) data for FY2023 for MW APPs
app_mw AS (

    {{ aggregate_app_data('stg_ga360__prd_day_country_platform_mw') }}

)

SELECT
    {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform']) }} AS traffic_pk,
    *
FROM web_mw

UNION ALL

SELECT * FROM app_mw
