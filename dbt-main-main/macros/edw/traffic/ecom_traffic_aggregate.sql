{% macro aggregate_web_data(model_name) %}

SELECT
        brand,
        traffic_date,
        CASE WHEN traffic_platform in('Web', '(not set)') THEN 'Web' ELSE traffic_platform
        END AS traffic_platform,
        SUM(traffic_count) AS traffic_count, --since we don't need country level data and need to aggregate the traffic,
        MAX(updated_at) AS updated_at -- source can have same day's traffic loaded on different dates as per country

    FROM {{ ref(model_name) }}
    WHERE traffic_date BETWEEN '2023-01-29' AND '2024-02-03'--Before 20230129 fetched from t_traffic, post 20240203 from GA4
    GROUP BY ALL

{% endmacro %}


{% macro aggregate_app_data(model_name) %}

    SELECT
        {{ dbt_utils.generate_surrogate_key(['brand','traffic_date','traffic_platform']) }} AS traffic_pk,
        brand,
        traffic_date,
        traffic_platform,
        SUM(traffic_count) AS traffic_count,
        MAX(updated_at) AS updated_at

    FROM {{ ref(model_name) }}
    WHERE traffic_date BETWEEN '2023-01-29' AND '2024-02-03'
        AND traffic_platform <> 'web' -- web data is not accurate and we're using aggregate_web_data macro for that
    GROUP BY ALL

{% endmacro %}