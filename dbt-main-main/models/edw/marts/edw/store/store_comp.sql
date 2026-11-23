{{
    config(
        materialized = 'incremental',
        unique_key= 'pk',
        incremental_strategy= 'merge',
        on_schema_change= 'sync_all_columns'
    )
}}

WITH store_comp_historical AS (
    SELECT *
    FROM
        {{ ref('stg_edw__t_store_comp') }}
),

store_comp_warehouse AS (
    SELECT *
    FROM
        {{ ref('int_store__add_hyperion_warehouse_store_numbers') }}
),

calendar AS (
    SELECT
        year_number,
        date_key AS date_day,
        week_number,
        LOWER(DAYNAME(date_key)) AS day_name
    FROM
        {{ ref('dim_retail_calendar') }}
    WHERE date_key >= '2025-02-02'
),

pivoted_final AS (
    SELECT
        week_number,
        day_name,
        store_number,
        year_number,
        is_comp_flag
    FROM
        {{ ref('int_store__hyperion_store_comp_pivoted') }}
),

joined_store_comp AS (
    SELECT
        c.date_day,
        final.store_number,
        final.is_comp_flag
    FROM
        pivoted_final AS final
    INNER JOIN calendar AS c ON final.year_number = c.year_number
        AND final.week_number = c.week_number
        AND final.day_name = c.day_name
),

max_store_comp AS (
    SELECT
        date_day,
        store_number,
        is_comp_flag
    FROM
        joined_store_comp
    QUALIFY ROW_NUMBER() OVER (PARTITION BY date_day, store_number ORDER BY is_comp_flag DESC) = 1
),

store_comp_hyperion AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['date_day','store_number']) }} AS pk,
        date_day,
        store_number,
        is_comp_flag,
        CURRENT_TIMESTAMP AS update_ts
    FROM max_store_comp
    WHERE date_day IS NOT NULL
    {% if is_incremental() %}
    AND update_ts > (SELECT MAX(update_ts) AS max_update FROM {{ this }})
    {% endif %}
),

unioned_store_comp AS (
    SELECT * FROM store_comp_hyperion
    {% if not is_incremental() %}
    UNION
    SELECT * FROM store_comp_historical
    {% endif %}
    UNION
    SELECT * FROM store_comp_warehouse
),

store_comp AS (
    SELECT
        pk,
        date_day,
        CAST(LTRIM(store_number, '0') AS VARCHAR(10)) AS store_number,
        is_comp_flag,
        CURRENT_TIMESTAMP AS update_ts
    FROM unioned_store_comp
)

SELECT * FROM store_comp