WITH item_transactions AS (
    SELECT
        material_id,
        event_date,
        style_id,
        SUM(quantity) as units_sold,
        SUM(revenue) as revenue,
        SUM(unit_cost) as unit_cost
    FROM {{ ref('fact_item_transaction_jc') }}
    GROUP BY ALL
),

item_behavior AS (
    SELECT
        event_date,
        material_id,
        style_id,
        COUNT_IF(is_add_to_cart = TRUE) as cart_additions,
        COUNT_IF(is_pdp_view = TRUE) as pdp_views,
        COUNT_IF(is_add_to_favorite = TRUE) as wishlist_adds
    FROM {{ ref('fact_item_event_jc') }}
    GROUP BY ALL
),

joined as (
    SELECT
        COALESCE(b.material_id, t.material_id) as material_id,
        COALESCE(b.event_date, t.event_date) as event_date,
        COALESCE(b.style_id, t.style_id) as style_id,
        IFNULL(units_sold, 0) as units_sold,
        ROUND(IFNULL(revenue, 0), 2) as revenue,
        ROUND(IFNULL(unit_cost, 0), 2) as unit_cost,
        IFNULL(cart_additions, 0) as cart_additions,
        IFNULL(pdp_views, 0) as pdp_views,
        IFNULL(wishlist_adds, 0) as wishlist_adds -- will always be false due to source data
    FROM item_transactions t
    FULL OUTER JOIN item_behavior b
        ON t.event_date = b.event_date
            AND t.material_id = b.material_id
),

calc_item_kpi AS(
    SELECT *,
        ROUND(DIV0NULL(units_sold, pdp_views),2) AS conversion_rate,
        ROUND(DIV0NULL(cart_additions, pdp_views),2) AS cart_addition_rate,
        ROUND(DIV0NULL(wishlist_adds, pdp_views),2) as favorite_rate, --will always be 0
        ROUND(DIV0NULL(revenue, pdp_views),2) as demand_per_view,
        CURRENT_TIMESTAMP as updated_at
    FROM joined
)
select * from calc_item_kpi