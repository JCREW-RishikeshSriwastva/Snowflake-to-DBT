WITH fact AS (
    SELECT
        session_key,
        user_id,
        session_date,
        revenue,
        units_sold,
        unit_cost,
        session_duration_in_seconds,
        total_page_views,
        login,
        welcome,
        pdp_views,
        search_results_views,
        view_item,
        select_item,
        add_to_cart,
        remove_from_cart,
        view_cart,
        add_to_favorite,
        remove_from_favorite,
        number_of_transactions
    FROM {{ ref('fact_session_jc') }}
),

users_by_date AS (
    SELECT
        session_date,
        COUNT(distinct user_id) as daily_distinct_users
    FROM fact
    GROUP BY session_date
),

dim AS (
    SELECT
        session_key,
        session_date,
        marketing_channel_source,
        CASE WHEN is_app = 'TRUE' THEN 'App' ELSE 'Web' end as web_or_app,
        device,
        is_engaged_session
    FROM {{ ref('dim_session_jc') }}
),

traffic AS (
    SELECT 
        traffic_date,
        CASE 
            WHEN traffic_platform in ('iOS','Android') THEN 'App' 
            WHEN traffic_platform = 'Web' THEN 'Web'
            ELSE NULL
        END AS web_or_app,
        SUM(traffic_count) AS traffic_count
    FROM {{ ref('ecom_traffic')}}
	WHERE brand = 'JC'
    GROUP BY ALL
),

combined AS (
    SELECT
        d.session_key,
        d.session_date,
        d.marketing_channel_source,
        d.web_or_app,
        d.device,
        d.is_engaged_session,
        f.user_id,
        u.daily_distinct_users,
        f.revenue,
        f.units_sold,
        f.unit_cost,
        f.session_duration_in_seconds,
        f.total_page_views,
        f.login,
        f.welcome,
        f.pdp_views,
        f.search_results_views,
        f.view_item,
        f.select_item,
        f.add_to_cart,
        f.remove_from_cart,
        f.view_cart,
        f.add_to_favorite,
        f.remove_from_favorite,
        f.number_of_transactions,
        t.traffic_count,
        t.traffic_date
    FROM dim d
    INNER JOIN fact f
        ON d.session_key = f.session_key
    LEFT JOIN traffic t
        ON d.session_date = t.traffic_date
        AND d.web_or_app = t.web_or_app
    LEFT JOIN users_by_date u
        ON d.session_date = u.session_date    
),

final AS(
    SELECT
       session_date,
       marketing_channel_source,
       web_or_app,
       device,
       COUNT(session_key) as session_count,
       MAX(daily_distinct_users) as daily_distinct_users,
       COUNT_IF(is_engaged_session = TRUE) as engaged_sessions,
       SUM(total_page_views) as total_page_views,
       SUM(login) as login, --always zero as we're excluding app data
       SUM(welcome) as welcome, --always zero as we're excluding app data
       SUM(pdp_views) as pdp_views,
       SUM(search_results_views) as search_results_views,
       SUM(view_item) as view_item,
       SUM(select_item) as select_item,
       SUM(add_to_cart) as add_to_cart,
       SUM(remove_from_cart) as remove_from_cart,
       SUM(view_cart) as view_cart,
       SUM(add_to_favorite) as add_to_favorite,
       SUM(remove_from_favorite) as remove_from_favorite,
       SUM(number_of_transactions) as number_of_transactions,
       SUM(session_duration_in_seconds) as session_duration_in_seconds,
       ROUND(SUM(revenue),2) as total_revenue,
       SUM(units_sold) as total_units,
       ROUND(SUM(unit_cost),2) as total_cost,
       MAX(traffic_count) as traffic_count,
from combined
group by all
)

SELECT *,
    /* 
    -- leaving these calculations for the BI engine
        (total_revenue - total_cost) as gross_margin,
        ROUND(DIV0NULL(total_revenue, traffic_count),2) as demand_per_session,
        ROUND(DIV0NULL(total_revenue, count_distinct_user),2) as customer_spend,
        ROUND(DIV0NULL(gross_margin, traffic_count),2) as GM_per_Session,
        ROUND(DIV0NULL(engaged_sessions, session_count),2) as engagement_rate,
    */
        CURRENT_TIMESTAMP as updated_at
    
FROM final