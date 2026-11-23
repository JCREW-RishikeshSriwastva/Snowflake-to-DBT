WITH store AS (
    SELECT store_number
    FROM {{ ref('store') }} 
    WHERE REGEXP_LIKE(TRIM(store_number), '^[a-zA-Z]{4}$') 
    AND store_number IS NOT NULL
),

calendar AS (
    SELECT date_key AS date_day
    FROM {{ ref('dim_retail_calendar') }}
    WHERE year_number >= 2025
),

joined_warehouse AS (
    SELECT DISTINCT
        date_day,
        store_number,
        TRUE AS is_comp_flag
    FROM store
    CROSS JOIN calendar
),

store_comp_warehouse AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['date_day','store_number']) }} AS pk,
        date_day,
        store_number,
        is_comp_flag,
        CURRENT_TIMESTAMP AS update_ts
    FROM joined_warehouse
)

SELECT * FROM store_comp_warehouse